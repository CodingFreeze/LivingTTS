import AppKit
import SwiftUI

struct MenuBarMenuView: View {
    let appController: AppController

    var body: some View {
        let preferences = appController.preferences

        Text("Listening layer for your Mac")
        Text(appController.statusMessage)
            .foregroundStyle(.secondary)

        Divider()

        Button("Read From Cursor") {
            appController.readFromCursor()
        }

        Button("Read Selected Text") {
            appController.readSelection()
        }

        Button(appController.playPauseLabel) {
            appController.togglePlayback()
        }
        .disabled(appController.playbackState == .capturing || appController.playbackState == .cleaning || appController.playbackState == .preparingSpeech)

        Button("Stop") {
            appController.stopPlayback()
        }
        .disabled(!appController.playbackState.isSpeakingLike && appController.lastCleanedPreview == nil)

        Button("Show Mini Player") {
            appController.showMiniPlayer()
        }

        Divider()

        Text("Hotkey: \(preferences.hotkeyDisplay)")
        Text("Backend: \(preferences.selectedBackend.displayName)")
        Text("Voice: \(appController.currentVoiceDisplayName)")
        Text("Speed: \(preferences.speedLabel)")

        if let lastCleanedPreview = appController.lastCleanedPreview {
            Divider()
            Text("Ready To Read")
            Text(lastCleanedPreview)
                .foregroundStyle(.secondary)
        } else if let lastCapturedPreview = appController.lastCapturedPreview {
            Divider()
            Text("Last Capture")
            Text(lastCapturedPreview)
                .foregroundStyle(.secondary)
        }

        if let hotkeyRegistrationError = appController.hotkeyRegistrationError {
            Divider()
            Text(hotkeyRegistrationError)
                .foregroundStyle(.red)
            Button("Open Input Monitoring Settings") {
                appController.openInputMonitoringSettings()
            }
        }

        Divider()

        SettingsLink {
            Label("Preferences…", systemImage: "gearshape")
        }

        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
