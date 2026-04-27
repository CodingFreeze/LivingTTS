import Carbon
import Foundation

struct GlobalHotkey: Equatable, Sendable {
    enum Preset: String, CaseIterable, Identifiable {
        case controlOptionR
        case optionSpace
        case controlOptionSpace

        var id: String { rawValue }

        var hotkey: GlobalHotkey {
            switch self {
            case .controlOptionR:
                GlobalHotkey(keyCode: UInt32(kVK_ANSI_R), modifiers: UInt32(controlKey | optionKey))
            case .optionSpace:
                GlobalHotkey(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey))
            case .controlOptionSpace:
                GlobalHotkey(keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey))
            }
        }

        var displayName: String {
            hotkey.displayString
        }
    }

    let keyCode: UInt32
    let modifiers: UInt32

    static let `default` = GlobalHotkey(
        keyCode: UInt32(kVK_ANSI_R),
        modifiers: UInt32(controlKey | optionKey)
    )

    var displayString: String {
        let parts = modifierSymbols + [keyDisplay]
        return parts.joined(separator: " + ")
    }

    var carbonModifiers: UInt32 {
        modifiers
    }

    private var modifierSymbols: [String] {
        var parts: [String] = []

        if modifiers & UInt32(controlKey) != 0 {
            parts.append("Control")
        }

        if modifiers & UInt32(optionKey) != 0 {
            parts.append("Option")
        }

        if modifiers & UInt32(shiftKey) != 0 {
            parts.append("Shift")
        }

        if modifiers & UInt32(cmdKey) != 0 {
            parts.append("Command")
        }

        return parts
    }

    private var keyDisplay: String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_Space: return "Space"
        default: return "Key \(keyCode)"
        }
    }
}
