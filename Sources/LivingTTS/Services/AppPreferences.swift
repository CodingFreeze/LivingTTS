import Foundation
import Observation

@Observable
final class AppPreferences {
    enum Backend: String, CaseIterable, Identifiable {
        case system
        case voxtralLocal
        case qwenLocal

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .system:
                "System Voice"
            case .voxtralLocal:
                "Voxtral Local"
            case .qwenLocal:
                "Qwen Local"
            }
        }
    }

    static let supportedSpeedRange: ClosedRange<Double> = 0.5 ... 3.0

    private enum Keys {
        static let selectedBackend = "selectedBackend"
        static let speechRateMultiplier = "speechRateMultiplier"
        static let preferredVoiceIdentifier = "preferredVoiceIdentifier"
        static let preferredVoiceName = "preferredVoiceName"
        static let hotkeyPreset = "hotkeyPreset"
        static let showsFloatingPlayerOnStart = "showsFloatingPlayerOnStart"
        static let keepsMiniPlayerPinned = "keepsMiniPlayerPinned"
        static let showsControlPanelOnLaunch = "showsControlPanelOnLaunch"
        static let usesDarkControlPanel = "usesDarkControlPanel"
        static let textCaptureMode = "textCaptureMode"
    }

    private let defaults: UserDefaults

    var selectedBackend: Backend {
        didSet { defaults.set(selectedBackend.rawValue, forKey: Keys.selectedBackend) }
    }

    var speechRateMultiplier: Double {
        didSet { defaults.set(speechRateMultiplier, forKey: Keys.speechRateMultiplier) }
    }

    var preferredVoiceIdentifier: String? {
        didSet { defaults.set(preferredVoiceIdentifier, forKey: Keys.preferredVoiceIdentifier) }
    }

    var preferredVoiceName: String {
        didSet { defaults.set(preferredVoiceName, forKey: Keys.preferredVoiceName) }
    }

    var hotkeyPreset: GlobalHotkey.Preset {
        didSet { defaults.set(hotkeyPreset.rawValue, forKey: Keys.hotkeyPreset) }
    }

    var showsFloatingPlayerOnStart: Bool {
        didSet { defaults.set(showsFloatingPlayerOnStart, forKey: Keys.showsFloatingPlayerOnStart) }
    }

    var keepsMiniPlayerPinned: Bool {
        didSet { defaults.set(keepsMiniPlayerPinned, forKey: Keys.keepsMiniPlayerPinned) }
    }

    var showsControlPanelOnLaunch: Bool {
        didSet { defaults.set(showsControlPanelOnLaunch, forKey: Keys.showsControlPanelOnLaunch) }
    }

    var usesDarkControlPanel: Bool {
        didSet { defaults.set(usesDarkControlPanel, forKey: Keys.usesDarkControlPanel) }
    }

    var textCaptureMode: TextCaptureMode {
        didSet { defaults.set(textCaptureMode.rawValue, forKey: Keys.textCaptureMode) }
    }

    var speedLabel: String {
        String(format: "%.2fx", speechRateMultiplier)
    }

    var globalHotkey: GlobalHotkey {
        hotkeyPreset.hotkey
    }

    var hotkeyDisplay: String {
        globalHotkey.displayString
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawBackend = defaults.string(forKey: Keys.selectedBackend),
           let backend = Backend(rawValue: rawBackend) {
            selectedBackend = backend
        } else {
            selectedBackend = .system
        }

        let storedSpeed = defaults.object(forKey: Keys.speechRateMultiplier) as? Double
        speechRateMultiplier = storedSpeed ?? 1.25

        preferredVoiceIdentifier = defaults.string(forKey: Keys.preferredVoiceIdentifier)
        preferredVoiceName = defaults.string(forKey: Keys.preferredVoiceName) ?? "System Default"

        if let rawPreset = defaults.string(forKey: Keys.hotkeyPreset),
           let preset = GlobalHotkey.Preset(rawValue: rawPreset) {
            hotkeyPreset = preset
        } else {
            hotkeyPreset = .controlOptionR
        }

        showsFloatingPlayerOnStart = defaults.object(forKey: Keys.showsFloatingPlayerOnStart) as? Bool ?? true
        keepsMiniPlayerPinned = defaults.object(forKey: Keys.keepsMiniPlayerPinned) as? Bool ?? false
        showsControlPanelOnLaunch = defaults.object(forKey: Keys.showsControlPanelOnLaunch) as? Bool ?? true
        usesDarkControlPanel = defaults.object(forKey: Keys.usesDarkControlPanel) as? Bool ?? false

        if let rawCaptureMode = defaults.string(forKey: Keys.textCaptureMode),
           let captureMode = TextCaptureMode(rawValue: rawCaptureMode) {
            textCaptureMode = captureMode
        } else {
            textCaptureMode = .cursorToEnd
        }
    }
}
