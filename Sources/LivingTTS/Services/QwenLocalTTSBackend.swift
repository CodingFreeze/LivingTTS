import AVFoundation
import Foundation

@MainActor
final class QwenLocalTTSBackend: NSObject, TTSBackend {
    let id = "qwen-local"
    let displayName = "Qwen Local"
    let supportedSpeedRange: ClosedRange<Double> = AppPreferences.supportedSpeedRange

    var playbackStateDidChange: ((PlaybackState) -> Void)?
    var progressDidChange: ((SpeechProgress?) -> Void)?

    private let endpoint = URL(string: "http://127.0.0.1:8091/v1/audio/speech")!
    private let serverBaseURL = URL(string: "http://127.0.0.1:8091")!
    private let serverLogPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/LivingTTS/qwen-local.log")
    private let model = ProcessInfo.processInfo.environment["LIVING_TTS_QWEN_MODEL"] ?? "mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit"
    private var currentConfiguration = SpeechConfiguration(speedMultiplier: 1.0, voiceIdentifier: "aiden", shouldPrewarm: false)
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
            VoiceOption(id: "aiden", displayName: "Aiden", subtitle: "English, sunny American male voice"),
            VoiceOption(id: "ryan", displayName: "Ryan", subtitle: "English, dynamic male voice"),
            VoiceOption(id: "serena", displayName: "Serena", subtitle: "Warm, gentle young female voice"),
            VoiceOption(id: "vivian", displayName: "Vivian", subtitle: "Bright, slightly edgy young female voice"),
            VoiceOption(id: "uncle_fu", displayName: "Uncle Fu", subtitle: "Low, mellow seasoned male voice"),
            VoiceOption(id: "dylan", displayName: "Dylan", subtitle: "Clear, natural Beijing male voice"),
            VoiceOption(id: "eric", displayName: "Eric", subtitle: "Lively Chengdu male voice"),
            VoiceOption(id: "ono_anna", displayName: "Ono Anna", subtitle: "Playful Japanese female voice"),
            VoiceOption(id: "sohee", displayName: "Sohee", subtitle: "Warm Korean female voice")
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

        fetchAndPlaySegment(segment: segment, segmentIndex: currentSegmentIndex, sessionID: sessionID)
    }

    private func requestSpeechAudio(for text: String) async throws -> Data {
        try await ensureLocalServerAvailable()

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 180

        let payload: [String: Any] = [
            "input": text,
            "model": model,
            "voice": currentConfiguration.voiceIdentifier ?? "aiden",
            "response_format": "wav",
            "speed": min(max(currentConfiguration.speedMultiplier, supportedSpeedRange.lowerBound), supportedSpeedRange.upperBound),
            "language": "English",
            "instructions": speedInstruction(for: currentConfiguration.speedMultiplier)
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        guard !data.isEmpty else {
            throw QwenLocalError.emptyAudioResponse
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
                    try await Task.sleep(for: .milliseconds(450))
                }
            }
        }

        throw lastError ?? QwenLocalError.emptyAudioResponse
    }

    private func ensureLocalServerAvailable() async throws {
        if await isServerReachable() {
            return
        }

        try startLocalServerIfNeeded()

        let deadline = Date().addingTimeInterval(35)
        while Date() < deadline {
            if await isServerReachable() {
                return
            }

            try await Task.sleep(for: .milliseconds(350))
        }

        throw QwenLocalError.serverStartupTimedOut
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
            throw QwenLocalError.serverLaunchFailed(command.executableURL.path)
        }
    }

    private func resolveServerCommand() throws -> ResolvedQwenServerCommand {
        let fileManager = FileManager.default
        let homeDirectory = fileManager.homeDirectoryForCurrentUser
        let configuredPath = ProcessInfo.processInfo.environment["LIVING_TTS_QWEN_PYTHON_PATH"]
        let workingDirectoryURL = homeDirectory.appendingPathComponent("qwen-tts-local")

        let candidatePaths = [
            configuredPath,
            workingDirectoryURL.appendingPathComponent(".venv/bin/python3").path(),
            workingDirectoryURL.appendingPathComponent(".venv/bin/python").path(),
            homeDirectory.appendingPathComponent("voxtral-local/.venv/bin/python3").path(),
            homeDirectory.appendingPathComponent("voxtral-local/.venv/bin/python").path()
        ].compactMap { $0 }

        for path in candidatePaths where fileManager.isExecutableFile(atPath: path) {
            var environment = ProcessInfo.processInfo.environment
            environment["PATH"] = [
                workingDirectoryURL.appendingPathComponent(".venv/bin").path(),
                environment["PATH"] ?? ""
            ]
            .filter { !$0.isEmpty }
            .joined(separator: ":")

            if fileManager.fileExists(atPath: workingDirectoryURL.appendingPathComponent(".venv").path()) {
                environment["VIRTUAL_ENV"] = workingDirectoryURL.appendingPathComponent(".venv").path()
            }

            return ResolvedQwenServerCommand(
                executableURL: URL(fileURLWithPath: path),
                arguments: ["-m", "mlx_audio.server", "--host", "127.0.0.1", "--port", "8091"],
                workingDirectoryURL: workingDirectoryURL,
                environment: environment
            )
        }

        throw QwenLocalError.serverExecutableMissing(candidatePaths.last ?? "~/qwen-tts-local/.venv/bin/python3")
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
                // Keep the current segment alive; retry if this segment is actually needed later.
            }
        }
    }

    private func play(audioData: Data, segmentIndex: Int, sessionID: UUID) throws {
        player = try AVAudioPlayer(data: audioData)
        player?.delegate = self
        player?.prepareToPlay()
        guard player?.play() == true else {
            throw QwenLocalError.playbackStartFailed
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
            if paragraph.count <= 260 {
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
                } else if current.count + sentence.count + 1 <= 260 {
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

    private func speedInstruction(for multiplier: Double) -> String {
        switch multiplier {
        case ..<0.85:
            return "Speak slowly and clearly."
        case 0.85..<1.15:
            return "Speak clearly at a natural pace."
        case 1.15..<1.6:
            return "Speak clearly at a slightly brisk pace."
        default:
            return "Speak clearly at a fast but intelligible pace."
        }
    }
}

private struct ResolvedQwenServerCommand {
    let executableURL: URL
    let arguments: [String]
    let workingDirectoryURL: URL
    let environment: [String: String]
}

private enum QwenLocalError: LocalizedError {
    case serverExecutableMissing(String)
    case serverLaunchFailed(String)
    case serverStartupTimedOut
    case emptyAudioResponse
    case playbackStartFailed

    var errorDescription: String? {
        switch self {
        case .serverExecutableMissing(let path):
            "Qwen Local could not find a Python executable at \(path). Install mlx-audio in ~/qwen-tts-local/.venv or set LIVING_TTS_QWEN_PYTHON_PATH."
        case .serverLaunchFailed(let path):
            "Qwen Local could not launch its MLX audio server from \(path)."
        case .serverStartupTimedOut:
            "Qwen Local started but did not become ready on port 8091."
        case .emptyAudioResponse:
            "Qwen Local returned empty audio for this segment."
        case .playbackStartFailed:
            "Qwen Local generated audio, but playback could not start."
        }
    }
}

extension QwenLocalTTSBackend: AVAudioPlayerDelegate {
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
            playbackStateDidChange?(.error(error?.localizedDescription ?? "Qwen Local could not decode the generated audio."))
        }
    }
}
