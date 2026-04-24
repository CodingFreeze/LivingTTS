import Foundation

enum PlaybackState: Equatable {
    case idle
    case capturing
    case cleaning
    case preparingSpeech
    case speaking
    case paused
    case error(String)

    var statusLabel: String {
        switch self {
        case .idle:
            "Ready"
        case .capturing:
            "Capturing selected text…"
        case .cleaning:
            "Cleaning text for speech…"
        case .preparingSpeech:
            "Preparing speech audio…"
        case .speaking:
            "Reading aloud"
        case .paused:
            "Paused"
        case .error(let message):
            message
        }
    }

    var isSpeakingLike: Bool {
        switch self {
        case .speaking, .paused:
            true
        case .idle, .capturing, .cleaning, .preparingSpeech, .error:
            false
        }
    }
}
