import SwiftUI

struct PreferencesView: View {
    let appController: AppController

    var body: some View {
        let currentPreferences = appController.preferences
        @Bindable var preferences = currentPreferences

        Form {
            Section("Speech") {
                Picker("Backend", selection: Binding(
                    get: { preferences.selectedBackend },
                    set: { appController.selectBackend($0) }
                )) {
                    ForEach(AppPreferences.Backend.allCases) { backend in
                        Text(backend.displayName).tag(backend)
                    }
                }

                Picker("Voice", selection: Binding(
                    get: { preferences.preferredVoiceIdentifier ?? appController.availableVoices.first?.id ?? "" },
                    set: { appController.selectVoice(identifier: $0) }
                )) {
                    ForEach(appController.availableVoices) { voice in
                        VStack(alignment: .leading) {
                            Text(voice.displayName).tag(voice.id)
                            if let subtitle = voice.subtitle {
                                Text(subtitle)
                            }
                        }
                        .tag(voice.id)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Speed")
                        Spacer()
                        Text(preferences.speedLabel)
                            .foregroundStyle(.secondary)
                    }

                    Slider(
                        value: Binding(
                            get: { preferences.speechRateMultiplier },
                            set: { appController.selectSpeed($0) }
                        ),
                        in: appController.currentBackendSpeedRange,
                        step: 0.25
                    )
                }
            }

            Section("Controls") {
                Picker("Read Mode", selection: Binding(
                    get: { preferences.textCaptureMode },
                    set: { appController.selectCaptureMode($0) }
                )) {
                    ForEach(TextCaptureMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Picker("Hotkey", selection: Binding(
                    get: { preferences.hotkeyPreset },
                    set: { appController.selectHotkeyPreset($0) }
                )) {
                    ForEach(GlobalHotkey.Preset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }

                Toggle("Show floating player when speech starts", isOn: Binding(
                    get: { preferences.showsFloatingPlayerOnStart },
                    set: { appController.setShowsFloatingPlayerOnStart($0) }
                ))

                Toggle("Keep mini-player pinned", isOn: Binding(
                    get: { preferences.keepsMiniPlayerPinned },
                    set: { appController.setMiniPlayerPinned($0) }
                ))
            }

            Section("Permissions") {
                Text("Selected-text capture uses Accessibility first, then a clipboard-preserving copy fallback.")
                    .foregroundStyle(.secondary)
                Text("macOS may also require Input Monitoring for the global hotkey or simulated copy fallback on some setups.")
                    .foregroundStyle(.secondary)
                Text("The MVP starts with local system speech. No cloud API is required.")
                    .foregroundStyle(.secondary)

                HStack {
                    Button("Open Accessibility Settings") {
                        appController.openAccessibilitySettings()
                    }

                    Button("Open Input Monitoring Settings") {
                        appController.openInputMonitoringSettings()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding(20)
    }
}
