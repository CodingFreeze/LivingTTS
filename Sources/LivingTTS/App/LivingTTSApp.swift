import AppKit
import SwiftUI

@main
struct LivingTTSApp: App {
    private let controlPanelWindow: NSWindow
    @State private var appController: AppController

    init() {
        let preferences = AppPreferences()
        let hotkeyService = GlobalHotkeyService()
        let textCaptureService = SystemTextCaptureService()
        let textCleaningService = MarkdownTextCleaningService()
        let ttsBackend = TTSBackendFactory.makeBackend(for: preferences.selectedBackend)
        let controller = AppController(
            preferences: preferences,
            hotkeyService: hotkeyService,
            textCaptureService: textCaptureService,
            textCleaningService: textCleaningService,
            ttsBackend: ttsBackend
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = AppConfig.displayName
        window.setContentSize(NSSize(width: 760, height: 560))
        window.minSize = NSSize(width: 700, height: 520)
        window.maxSize = NSSize(width: 1400, height: 1200)
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(rootView: MiniPlayerPanelView(appController: controller))

        controller.registerControlPanelWindow(window)

        self.controlPanelWindow = window
        _appController = State(initialValue: controller)
    }

    var body: some Scene {
        MenuBarExtra(AppConfig.displayName, systemImage: "waveform.badge.mic") {
            MenuBarMenuView(appController: appController)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            PreferencesView(appController: appController)
                .frame(minWidth: 620, minHeight: 560)
        }
        .defaultSize(width: 620, height: 560)
    }
}
