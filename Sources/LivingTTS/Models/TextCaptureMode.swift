import Foundation

enum TextCaptureMode: String, CaseIterable, Identifiable, Sendable {
    case selectedText
    case cursorToEnd

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .selectedText:
            "Selected Text"
        case .cursorToEnd:
            "From Cursor"
        }
    }
}
