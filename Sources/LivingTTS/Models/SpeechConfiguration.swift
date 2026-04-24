import Foundation

struct SpeechConfiguration: Equatable, Sendable {
    let speedMultiplier: Double
    let voiceIdentifier: String?
    let shouldPrewarm: Bool
}
