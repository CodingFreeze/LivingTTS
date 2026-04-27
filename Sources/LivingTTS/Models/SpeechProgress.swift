import Foundation

struct SpeechProgress: Equatable, Sendable {
    let currentSegmentIndex: Int
    let totalSegments: Int
    let currentPreview: String

    var progressLabel: String {
        "\(currentSegmentIndex + 1) of \(totalSegments)"
    }
}
