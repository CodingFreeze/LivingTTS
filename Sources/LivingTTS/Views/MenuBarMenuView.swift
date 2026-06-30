import AppKit
import SwiftUI

struct MenuBarMenuView: View {
    let appController: AppController

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Living TTS")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.primaryText)

                Text("Native reading controls for any text on your Mac.")
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.secondaryText)

                statusBadge
            }

            Divider()

            Button("Show Control Panel") {
                appController.showMiniPlayer()
            }

            Button("Read Selected Text") {
                appController.readSelection()
            }

            Button("Read From Cursor") {
                appController.readFromCursor()
            }

            Button(appController.playPauseLabel) {
                appController.togglePlayback()
            }
            .disabled(!appController.canTogglePlayback)

            Button("Stop") {
                appController.stopPlayback()
            }
            .disabled(!appController.canStopPlayback)

            Divider()

            Button("Advanced Settings") {
                appController.openSettingsWindow()
            }

            Button("Reset Panel Position") {
                appController.resetControlPanelFrame()
            }

            if appController.shouldHighlightPermissions {
                Divider()

                Button("Open Accessibility Settings") {
                    appController.openAccessibilitySettings()
                }

                Button("Open Input Monitoring Settings") {
                    appController.openInputMonitoringSettings()
                }
            }

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding(16)
        .frame(minWidth: 230)
    }

    private var statusBadge: some View {
        let descriptor = ControlPanelTheme.badgeDescriptor(for: appController.playbackState)
        return ControlPanelBadge(text: descriptor.text, fill: descriptor.fill, foreground: descriptor.foreground)
    }
}
