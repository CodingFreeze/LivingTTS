import AVFoundation
import Foundation

@MainActor
final class VoxtralLocalTTSBackend: NSObject, TTSBackend {
    let id = "voxtral-local"
    let displayName = "Voxtral Local"
    let supportedSpeedRange: ClosedRange<Double> = AppPreferences.supportedSpeedRange

    var playbackStateDidChange: ((PlaybackState) -> Void)?
    var progressDidChange: ((SpeechProgress?) -> Void)?

    private let endpoint = URL(string: "http://127.0.0.1:8000/v1/audio/speech")!
    private let serverBaseURL = URL(string: "http://127.0.0.1:8000")!
    private let serverLogPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/LivingTTS/voxtral-local.log")
    private let model = "mlx-community/Voxtral-4B-TTS-2603-mlx-4bit"
    private var currentConfiguration = SpeechConfiguration(speedMultiplier: 1.0, voiceIdentifier: "casual_male", shouldPrewarm: false)
    private var player: AVAudioPlayer?
    private var pendingSegments: [String] = []
    private var currentSegmentIndex = 0
    private var generationTask: Task<Void, Never>?
    private var isPaused = false
    private var localServerProcess: Process?
    private var playbackSessionID = UUID()
    private var prefetchedAudio: [Int: Data] = [:]
    private var prefetchTasks: [Int: Task<Void, Never>] = [:]

    func availableVoices() -> [VoiceOption] {
        [
            VoiceOption(id: "casual_male", displayName: "Casual Male", subtitle: "English, steady and conversational"),
            VoiceOption(id: "cheerful_female", displayName: "Cheerful Female", subtitle: "English, brighter delivery"),
            VoiceOption(id: "neutral_female", displayName: "Neutral Female", subtitle: "English, balanced delivery"),
            VoiceOption(id: "neutral_male", displayName: "Neutral Male", subtitle: "English, even delivery"),
            VoiceOption(id: "pt_male", displayName: "Portuguese Male", subtitle: "Portuguese preset voice")
        ]
    }

    func updateConfiguration(_ configuration: SpeechConfiguration) {
        currentConfiguration = configuration
    }

    func prepareForPlayback(configuration: SpeechConfiguration) {
        currentConfiguration = configuration
    }

    func startPlayback(_ text: CleanedText, configuration: SpeechConfiguration) {
        stop()

        let segments = splitIntoSegments(text.spokenText)
        guard !segments.isEmpty else {
            playbackStateDidChange?(.error("There was nothing speakable after cleanup."))
            return
        }

        currentConfiguration = configuration
        pendingSegments = segments
        currentSegmentIndex = 0
        prefetchedAudio = [:]
        prefetchTasks = [:]
        isPaused = false
        playbackSessionID = UUID()
        generateAndPlayCurrentSegment()
    }

    func pause() {
        guard let player, player.isPlaying else { return }
        player.pause()
        isPaused = true
        playbackStateDidChange?(.paused)
    }

    func resume() {
        guard let player, isPaused else { return }
        isPaused = false
        player.play()
        playbackStateDidChange?(.speaking)
    }

    func stop() {
        generationTask?.cancel()
        generationTask = nil
        prefetchTasks.values.forEach { $0.cancel() }
        prefetchTasks = [:]
        player?.stop()
        player = nil
        pendingSegments = []
        prefetchedAudio = [:]
        currentSegmentIndex = 0
        isPaused = false
        playbackSessionID = UUID()
        progressDidChange?(nil)
        playbackStateDidChange?(.idle)
    }

    private func generateAndPlayCurrentSegment() {
        guard pendingSegments.indices.contains(currentSegmentIndex) else {
            progressDidChange?(nil)
            playbackStateDidChange?(.idle)
            return
        }

        let segment = pendingSegments[currentSegmentIndex]
        progressDidChange?(
            SpeechProgress(
                currentSegmentIndex: currentSegmentIndex,
                totalSegments: pendingSegments.count,
                currentPreview: segment
            )
        )
        playbackStateDidChange?(.preparingSpeech)
        let sessionID = playbackSessionID

        if let audioData = prefetchedAudio.removeValue(forKey: currentSegmentIndex) {
            generationTask?.cancel()
            generationTask = nil
            do {
                try play(audioData: audioData, segmentIndex: currentSegmentIndex, sessionID: sessionID)
            } catch {
                progressDidChange?(nil)
                playbackStateDidChange?(.error(error.localizedDescription))
            }
            return
        }

        fetchAndPlaySegment(
            segment: segment,
            segmentIndex: currentSegmentIndex,
            sessionID: sessionID
        )
    }

    private func requestSpeechAudio(for text: String) async throws -> Data {
        try await ensureLocalServerAvailable()

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120

        let payload: [String: Any] = [
            "input": text,
            "model": model,
            "response_format": "wav",
            "speed": min(max(currentConfiguration.speedMultiplier, supportedSpeedRange.lowerBound), supportedSpeedRange.upperBound),
            "voice": currentConfiguration.voiceIdentifier ?? "casual_male"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        guard !data.isEmpty else {
            throw VoxtralLocalError.emptyAudioResponse
        }

        return data
    }

    private func requestSpeechAudioWithRetry(for text: String) async throws -> Data {
        let maxAttempts = 2
        var lastError: Error?

        for attempt in 1...maxAttempts {
            do {
                return try await requestSpeechAudio(for: text)
            } catch {
                lastError = error
                if attempt < maxAttempts {
                    try await Task.sleep(for: .milliseconds(350))
                }
            }
        }

        throw lastError ?? VoxtralLocalError.emptyAudioResponse
    }

    private func ensureLocalServerAvailable() async throws {
        if await isServerReachable() {
            return
        }

        try startLocalServerIfNeeded()

        let deadline = Date().addingTimeInterval(20)
        while Date() < deadline {
            if await isServerReachable() {
                return
            }

            try await Task.sleep(for: .milliseconds(250))
        }

        throw VoxtralLocalError.serverStartupTimedOut
    }

    private func isServerReachable() async -> Bool {
        var request = URLRequest(url: serverBaseURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 1

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return response is HTTPURLResponse
        } catch {
            return false
        }
    }

    private func startLocalServerIfNeeded() throws {
        if let process = localServerProcess, process.isRunning {
            return
        }

        let command = try resolveServerCommand()
        let process = Process()
        process.executableURL = command.executableURL
        process.arguments = command.arguments
        process.currentDirectoryURL = command.workingDirectoryURL
        process.environment = command.environment

        let logDirectory = serverLogPath.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: logDirectory, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: serverLogPath.path) {
            FileManager.default.createFile(atPath: serverLogPath.path, contents: nil)
        }

        if let logHandle = FileHandle(forWritingAtPath: serverLogPath.path) {
            _ = try? logHandle.seekToEnd()
            process.standardOutput = logHandle
            process.standardError = logHandle
        }

        process.terminationHandler = { [weak self] terminatedProcess in
            Task { @MainActor in
                guard let self else { return }
                if self.localServerProcess?.processIdentifier == terminatedProcess.processIdentifier {
                    self.localServerProcess = nil
                }
            }
        }

        do {
            try process.run()
            localServerProcess = process
        } catch {
            throw VoxtralLocalError.serverLaunchFailed(command.executableURL.path)
        }
    }

    private func resolveServerCommand() throws -> ResolvedServerCommand {
        let fileManager = FileManager.default
        let homeDirectory = fileManager.homeDirectoryForCurrentUser
        let configuredPath = ProcessInfo.processInfo.environment["LIVING_TTS_VOXTRAL_PYTHON_PATH"]
        let workingDirectoryURL = homeDirectory.appendingPathComponent("voxtral-local")

        let candidatePaths = [
            configuredPath,
            workingDirectoryURL.appendingPathComponent(".venv/bin/python3").path(),
            workingDirectoryURL.appendingPathComponent(".venv/bin/python").path()
        ].compactMap { $0 }

        for path in candidatePaths where fileManager.isExecutableFile(atPath: path) {
            var environment = ProcessInfo.processInfo.environment
            environment["VIRTUAL_ENV"] = workingDirectoryURL.appendingPathComponent(".venv").path()
            environment["PATH"] = [
                workingDirectoryURL.appendingPathComponent(".venv/bin").path(),
                environment["PATH"] ?? ""
            ]
            .filter { !$0.isEmpty }
            .joined(separator: ":")

            return ResolvedServerCommand(
                executableURL: URL(fileURLWithPath: path),
                arguments: ["-m", "mlx_audio.server", "--host", "127.0.0.1", "--port", "8000"],
                workingDirectoryURL: workingDirectoryURL,
                environment: environment
            )
        }

        throw VoxtralLocalError.serverExecutableMissing(candidatePaths.last ?? "~/voxtral-local/.venv/bin/python3")
    }

    private func fetchAndPlaySegment(segment: String, segmentIndex: Int, sessionID: UUID) {
        generationTask?.cancel()
        generationTask = Task { [weak self] in
            guard let self else { return }

            do {
                let audioData = try await self.requestSpeechAudioWithRetry(for: segment)
                guard !Task.isCancelled, self.playbackSessionID == sessionID, self.currentSegmentIndex == segmentIndex else { return }
                try self.play(audioData: audioData, segmentIndex: segmentIndex, sessionID: sessionID)
            } catch {
                guard !Task.isCancelled, self.playbackSessionID == sessionID else { return }
                self.progressDidChange?(nil)
                self.playbackStateDidChange?(.error(error.localizedDescription))
            }
        }
    }

    private func prefetchNextSegment(after segmentIndex: Int, sessionID: UUID) {
        let nextIndex = segmentIndex + 1
        guard pendingSegments.indices.contains(nextIndex) else { return }
        guard prefetchedAudio[nextIndex] == nil, prefetchTasks[nextIndex] == nil else { return }

        let nextSegment = pendingSegments[nextIndex]
        prefetchTasks[nextIndex] = Task { [weak self] in
            guard let self else { return }

            defer {
                Task { @MainActor in
                    self.prefetchTasks[nextIndex] = nil
                }
            }

            do {
                let audioData = try await self.requestSpeechAudioWithRetry(for: nextSegment)
                guard !Task.isCancelled else { return }

                await MainActor.run {
                    guard self.playbackSessionID == sessionID else { return }
                    self.prefetchedAudio[nextIndex] = audioData
                }
            } catch {
                // Keep playback alive for the current segment; we'll surface the failure only if the next segment is actually needed.
            }
        }
    }

    private func play(audioData: Data, segmentIndex: Int, sessionID: UUID) throws {
        player = try AVAudioPlayer(data: audioData)
        player?.delegate = self
        player?.prepareToPlay()
        guard player?.play() == true else {
            throw VoxtralLocalError.playbackStartFailed
        }
        playbackStateDidChange?(.speaking)
        prefetchNextSegment(after: segmentIndex, sessionID: sessionID)
    }

    private func splitIntoSegments(_ text: String) -> [String] {
        var segments: [String] = []
        let paragraphs = text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for paragraph in paragraphs {
            if paragraph.count <= 320 {
                segments.append(paragraph)
                continue
            }

            var current = ""
            let sentences = paragraph
                .replacingMatches(pattern: #"([.!?])\s+"#, with: "$1\n")
                .split(separator: "\n")
                .map(String.init)

            for sentence in sentences {
                if current.isEmpty {
                    current = sentence
                } else if current.count + sentence.count + 1 <= 320 {
                    current += " " + sentence
                } else {
                    segments.append(current)
                    current = sentence
                }
            }

            if !current.isEmpty {
                segments.append(current)
            }
        }

        return segments
    }
}

private struct ResolvedServerCommand {
    let executableURL: URL
    let arguments: [String]
    let workingDirectoryURL: URL
    let environment: [String: String]
}

private enum VoxtralLocalError: LocalizedError {
    case serverExecutableMissing(String)
    case serverLaunchFailed(String)
    case serverStartupTimedOut
    case emptyAudioResponse
    case playbackStartFailed

    var errorDescription: String? {
        switch self {
        case .serverExecutableMissing(let path):
            "Voxtral Local could not find its local server executable at \(path)."
        case .serverLaunchFailed(let path):
            "Voxtral Local could not launch its local server from \(path)."
        case .serverStartupTimedOut:
            "Voxtral Local started but did not become ready on port 8000."
        case .emptyAudioResponse:
            "Voxtral Local returned empty audio for this segment."
        case .playbackStartFailed:
            "Voxtral Local generated audio, but playback could not start."
        }
    }
}

extension VoxtralLocalTTSBackend: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            currentSegmentIndex += 1

            if currentSegmentIndex < pendingSegments.count {
                generateAndPlayCurrentSegment()
            } else {
                pendingSegments = []
                currentSegmentIndex = 0
                progressDidChange?(nil)
                playbackStateDidChange?(.idle)
            }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {
        Task { @MainActor in
            progressDidChange?(nil)
            playbackStateDidChange?(.error(error?.localizedDescription ?? "Voxtral Local could not decode the generated audio."))
        }
    }
}
