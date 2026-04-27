import Foundation

struct CapturedText: Sendable {
    enum Source: String, Sendable {
        case accessibilitySelection
        case accessibilityCursorToEnd
        case accessibilityPointerToEnd
        case clipboardFallback
        case manualPaste

        var displayName: String {
            switch self {
            case .accessibilitySelection:
                "Accessibility"
            case .accessibilityCursorToEnd:
                "cursor to end"
            case .accessibilityPointerToEnd:
                "pointer to end"
            case .clipboardFallback:
                "clipboard fallback"
            case .manualPaste:
                "manual paste"
            }
        }
    }

    let rawText: String
    let source: Source
}
