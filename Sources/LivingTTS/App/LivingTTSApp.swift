import SwiftUI

@main
struct LivingTTSApp: App {
    private let miniPlayerPanelController: MiniPlayerPanelController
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
        let miniPlayerPanelController = MiniPlayerPanelController(appController: controller)
        controller.attachMiniPlayer(miniPlayerPanelController)
        self.miniPlayerPanelController = miniPlayerPanelController
        _appController = State(
            initialValue: controller
        )
    }

    var body: some Scene {
        MenuBarExtra(AppConfig.displayName, systemImage: "waveform.badge.mic") {
            MenuBarMenuView(appController: appController)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            PreferencesView(appController: appController)
                .frame(minWidth: 460, minHeight: 340)
        }
        .defaultSize(width: 460, height: 340)
    }
}
