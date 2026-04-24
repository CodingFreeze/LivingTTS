import Carbon
import CoreGraphics
import Foundation

private func livingTTSHotkeyEventHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    var hotkeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotkeyID
    )

    guard status == noErr,
          hotkeyID.signature == GlobalHotkeyService.hotkeySignature,
          hotkeyID.id == GlobalHotkeyService.hotkeyID else {
        return OSStatus(eventNotHandledErr)
    }

    NotificationCenter.default.post(name: GlobalHotkeyService.didPressHotkeyNotification, object: nil)
    return noErr
}

final class GlobalHotkeyService {
    static let didPressHotkeyNotification = Notification.Name("LivingTTS.GlobalHotkeyPressed")

    enum RegistrationError: LocalizedError {
        case inputMonitoringPermissionRequired
        case installHandler(OSStatus)
        case registerHotkey(OSStatus)

        var errorDescription: String? {
            switch self {
            case .inputMonitoringPermissionRequired:
                "Living TTS needs Input Monitoring permission for the global hotkey. Enable it in System Settings > Privacy & Security > Input Monitoring, then relaunch the app."
            case .installHandler(let status):
                "Unable to install global hotkey handler (\(status))."
            case .registerHotkey(let status):
                "Unable to register the global hotkey (\(status))."
            }
        }
    }

    static let hotkeySignature = OSType(0x4C545453) // LTTS
    static let hotkeyID = UInt32(1)

    private static let eventSpec = EventTypeSpec(
        eventClass: OSType(kEventClassKeyboard),
        eventKind: UInt32(kEventHotKeyPressed)
    )
    private static let eventHandler: EventHandlerUPP = livingTTSHotkeyEventHandler

    private var didInstallHandler = false
    private var hotKeyRef: EventHotKeyRef?

    func register(_ hotkey: GlobalHotkey) throws {
        guard ensureListenEventAccess() else {
            throw RegistrationError.inputMonitoringPermissionRequired
        }

        try installHandlerIfNeeded()

        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        let eventHotKeyID = EventHotKeyID(signature: Self.hotkeySignature, id: Self.hotkeyID)
        var registeredHotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.carbonModifiers,
            eventHotKeyID,
            GetApplicationEventTarget(),
            0,
            &registeredHotKeyRef
        )

        guard status == noErr else {
            throw RegistrationError.registerHotkey(status)
        }

        self.hotKeyRef = registeredHotKeyRef
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
    }

    private func installHandlerIfNeeded() throws {
        guard !didInstallHandler else { return }

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.eventHandler,
            1,
            [Self.eventSpec],
            nil,
            nil
        )

        guard status == noErr else {
            throw RegistrationError.installHandler(status)
        }

        didInstallHandler = true
    }

    private func ensureListenEventAccess() -> Bool {
        if CGPreflightListenEventAccess() {
            return true
        }

        return CGRequestListenEventAccess()
    }
}
