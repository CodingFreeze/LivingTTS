import Foundation

@MainActor
protocol TTSBackend: AnyObject {
    var supportedSpeedRange: ClosedRange<Double> { get }
    var playbackStateDidChange: ((PlaybackState) -> Void)? { get set }
    var progressDidChange: ((SpeechProgress?) -> Void)? { get set }

    func availableVoices() -> [VoiceOption]
    func updateConfiguration(_ configuration: SpeechConfiguration)
    func prepareForPlayback(configuration: SpeechConfiguration)
    func startPlayback(_ text: CleanedText, configuration: SpeechConfiguration)
    func pause()
    func resume()
    func stop()
}
