import AVFoundation
import Foundation

@MainActor
final class VoxtralLocalTTSBackend: NSObject, TTSBackend {
    let id = "voxtral-local"
    let displayName = "Voxtral Local"
    let supportedSpeedRange: ClosedRange<Double> = 0.75 ... 2.0

    var playbackStateDidChange: ((PlaybackState) -> Void)?
    var progressDidChange: ((SpeechProgress?) -> Void)?

    private let endpoint = URL(string: "http://127.0.0.1:8000/v1/audio/speech")!
    private let model = "mistralai/Voxtral-4B-TTS-2603"
    private var currentConfiguration = SpeechConfiguration(speedMultiplier: 1.0, voiceIdentifier: "casual_male", shouldPrewarm: false)
    private var player: AVAudioPlayer?
    private var pendingSegments: [String] = []
    private var currentSegmentIndex = 0
    private var generationTask: Task<Void, Never>?
    private var isPaused = false

    func availableVoices() -> [VoiceOption] {
        [
            VoiceOption(id: "casual_male", displayName: "Casual Male", subtitle: "English, local Voxtral server")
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
        isPaused = false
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
        player?.stop()
        player = nil
        pendingSegments = []
        currentSegmentIndex = 0
        isPaused = false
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

        generationTask = Task { [weak self] in
            guard let self else { return }

            do {
                let audioData = try await self.requestSpeechAudio(for: segment)
                guard !Task.isCancelled else { return }
                try await self.play(audioData: audioData)
            } catch {
                guard !Task.isCancelled else { return }
                self.progressDidChange?(nil)
                self.playbackStateDidChange?(.error("Voxtral Local is not available. Start the local server on port 8000, then try again."))
            }
        }
    }

    private func requestSpeechAudio(for text: String) async throws -> Data {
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

        return data
    }

    private func play(audioData: Data) async throws {
        player = try AVAudioPlayer(data: audioData)
        player?.delegate = self
        player?.prepareToPlay()
        player?.play()
        playbackStateDidChange?(.speaking)
    }

    private func splitIntoSegments(_ text: String) -> [String] {
        var segments: [String] = []
        var current = ""

        for sentence in text.replacingMatches(pattern: #"([.!?])\s+"#, with: "$1\n").split(separator: "\n").map(String.init) {
            if current.isEmpty {
                current = sentence
            } else if current.count + sentence.count + 1 <= 500 {
                current += " " + sentence
            } else {
                segments.append(current)
                current = sentence
            }
        }

        if !current.isEmpty {
            segments.append(current)
        }

        return segments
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
}
