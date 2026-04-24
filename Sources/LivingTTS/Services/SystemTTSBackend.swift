import AVFAudio
import Foundation

@MainActor
final class SystemTTSBackend: NSObject, TTSBackend {
    let id = "system"
    let displayName = "System Voice"
    let supportedSpeedRange: ClosedRange<Double> = AppPreferences.supportedSpeedRange

    var playbackStateDidChange: ((PlaybackState) -> Void)?
    var progressDidChange: ((SpeechProgress?) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private let warmupSynthesizer = AVSpeechSynthesizer()
    private var queuedSegments: [String] = []
    private var currentSegmentIndex = 0
    private var currentConfiguration = SpeechConfiguration(speedMultiplier: 1.25, voiceIdentifier: nil, shouldPrewarm: true)
    private var isStopping = false
    private var didPrewarmVoiceIDs: Set<String> = []

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func availableVoices() -> [VoiceOption] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix("en") }
            .sorted { lhs, rhs in
                let lhsScore = voiceRank(lhs)
                let rhsScore = voiceRank(rhs)
                if lhsScore == rhsScore {
                    if lhs.language == rhs.language {
                        return lhs.name < rhs.name
                    }
                    return lhs.language < rhs.language
                }
                return lhsScore > rhsScore
            }
            .map { voice in
                VoiceOption(
                    id: voice.identifier,
                    displayName: voice.name,
                    subtitle: Locale.current.localizedString(forIdentifier: voice.language) ?? voice.language
                )
            }
    }

    func updateConfiguration(_ configuration: SpeechConfiguration) {
        currentConfiguration = configuration
        if configuration.shouldPrewarm {
            prepareForPlayback(configuration: configuration)
        }
    }

    func prepareForPlayback(configuration: SpeechConfiguration) {
        guard configuration.shouldPrewarm else { return }

        let voiceID = configuration.voiceIdentifier ?? "system-default"
        guard !didPrewarmVoiceIDs.contains(voiceID),
              !warmupSynthesizer.isSpeaking,
              !warmupSynthesizer.isPaused else {
            return
        }

        currentConfiguration = configuration
        didPrewarmVoiceIDs.insert(voiceID)

        let utterance = AVSpeechUtterance(string: " ")
        utterance.rate = utteranceRate(for: configuration.speedMultiplier)
        utterance.voice = configuration.voiceIdentifier.flatMap(AVSpeechSynthesisVoice.init(identifier:))
        utterance.volume = 0.0
        utterance.prefersAssistiveTechnologySettings = false
        utterance.preUtteranceDelay = 0
        utterance.postUtteranceDelay = 0
        warmupSynthesizer.speak(utterance)
    }

    func startPlayback(_ text: CleanedText, configuration: SpeechConfiguration) {
        cancelWarmupIfNeeded()
        stop()

        let segments = splitIntoSegments(text.spokenText)
        guard !segments.isEmpty else {
            playbackStateDidChange?(.error("There was nothing speakable after cleanup."))
            return
        }

        currentConfiguration = configuration
        queuedSegments = segments
        currentSegmentIndex = 0
        isStopping = false
        speakCurrentSegment()
    }

    func pause() {
        guard synthesizer.isSpeaking else { return }
        synthesizer.pauseSpeaking(at: .word)
    }

    func resume() {
        guard synthesizer.isPaused else { return }
        synthesizer.continueSpeaking()
    }

    func stop() {
        isStopping = true
        queuedSegments = []
        currentSegmentIndex = 0
        progressDidChange?(nil)

        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        } else {
            playbackStateDidChange?(.idle)
        }
    }

    private func cancelWarmupIfNeeded() {
        guard warmupSynthesizer.isSpeaking || warmupSynthesizer.isPaused else { return }
        warmupSynthesizer.stopSpeaking(at: .immediate)
    }

    private func speakCurrentSegment() {
        guard queuedSegments.indices.contains(currentSegmentIndex) else {
            progressDidChange?(nil)
            playbackStateDidChange?(.idle)
            return
        }

        let segment = queuedSegments[currentSegmentIndex]
        let utterance = AVSpeechUtterance(string: segment)
        utterance.rate = utteranceRate(for: currentConfiguration.speedMultiplier)
        utterance.voice = currentConfiguration.voiceIdentifier.flatMap(AVSpeechSynthesisVoice.init(identifier:))
        utterance.prefersAssistiveTechnologySettings = false
        utterance.preUtteranceDelay = 0.02
        utterance.postUtteranceDelay = 0.05

        progressDidChange?(
            SpeechProgress(
                currentSegmentIndex: currentSegmentIndex,
                totalSegments: queuedSegments.count,
                currentPreview: segment
            )
        )

        synthesizer.speak(utterance)
    }

    private func utteranceRate(for multiplier: Double) -> Float {
        let clamped = min(max(multiplier, supportedSpeedRange.lowerBound), supportedSpeedRange.upperBound)
        let normalized = (clamped - supportedSpeedRange.lowerBound) / (supportedSpeedRange.upperBound - supportedSpeedRange.lowerBound)
        let minRate = Double(AVSpeechUtteranceMinimumSpeechRate)
        let maxRate = Double(AVSpeechUtteranceMaximumSpeechRate)
        return Float(minRate + normalized * (maxRate - minRate))
    }

    private func splitIntoSegments(_ text: String) -> [String] {
        let paragraphs = text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var segments: [String] = []

        for paragraph in paragraphs {
            if paragraph.count <= 260 {
                segments.append(paragraph)
                continue
            }

            var current = ""
            let sentenceCandidates = paragraph
                .replacingMatches(pattern: #"([.!?])\s+"#, with: "$1\n")
                .split(separator: "\n")
                .map(String.init)

            for sentence in sentenceCandidates {
                if current.isEmpty {
                    current = sentence
                    continue
                }

                if current.count + sentence.count + 1 <= 260 {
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

    private func voiceRank(_ voice: AVSpeechSynthesisVoice) -> Int {
        let languageBonus = voice.language.lowercased() == Locale.current.identifier.lowercased() ? 2 : 0
        let nameBonus = preferredEnglishVoiceNames.contains(voice.name.lowercased()) ? 3 : 0
        let qualityScore: Int
        switch voice.quality {
        case .premium:
            qualityScore = 30
        case .enhanced:
            qualityScore = 20
        default:
            qualityScore = 10
        }

        return qualityScore + languageBonus + nameBonus
    }

    private var preferredEnglishVoiceNames: Set<String> {
        [
            "ava",
            "allison",
            "samantha",
            "tom",
            "daniel",
            "serena",
            "jamie",
            "zoe"
        ]
    }
}

extension SystemTTSBackend: @preconcurrency AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        playbackStateDidChange?(.speaking)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didPause utterance: AVSpeechUtterance) {
        playbackStateDidChange?(.paused)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didContinue utterance: AVSpeechUtterance) {
        playbackStateDidChange?(.speaking)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        progressDidChange?(nil)
        playbackStateDidChange?(.idle)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        guard !isStopping else {
            isStopping = false
            progressDidChange?(nil)
            playbackStateDidChange?(.idle)
            return
        }

        currentSegmentIndex += 1

        if currentSegmentIndex < queuedSegments.count {
            speakCurrentSegment()
        } else {
            queuedSegments = []
            currentSegmentIndex = 0
            progressDidChange?(nil)
            playbackStateDidChange?(.idle)
        }
    }
}
