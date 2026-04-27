import SwiftUI

struct PreferencesView: View {
    let appController: AppController

    var body: some View {
        let currentPreferences = appController.preferences
        @Bindable var preferences = currentPreferences

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                ControlPanelCard(title: "Panel Behavior", eyebrow: "Workspace") {
                    VStack(alignment: .leading, spacing: 14) {
                        ToggleRow(
                            title: "Show control panel when the app launches",
                            detail: "Open the control panel immediately so the app is ready without extra setup.",
                            isOn: Binding(
                                get: { preferences.showsControlPanelOnLaunch },
                                set: { appController.setShowsControlPanelOnLaunch($0) }
                            )
                        )

                        ToggleRow(
                            title: "Use dark control panel",
                            detail: "Apply the darker panel theme to the controls window.",
                            isOn: Binding(
                                get: { preferences.usesDarkControlPanel },
                                set: { appController.setUsesDarkControlPanel($0) }
                            )
                        )

                        ToggleRow(
                            title: "Keep the panel pinned above other windows",
                            detail: "Useful when you want Living TTS to stay in reach while working across apps.",
                            isOn: Binding(
                                get: { preferences.keepsMiniPlayerPinned },
                                set: { appController.setMiniPlayerPinned($0) }
                            )
                        )

                        ToggleRow(
                            title: "Reveal the panel automatically when reading starts",
                            detail: "If the panel is hidden, bring it forward during capture and playback.",
                            isOn: Binding(
                                get: { preferences.showsFloatingPlayerOnStart },
                                set: { appController.setShowsFloatingPlayerOnStart($0) }
                            )
                        )
                    }
                }

                ControlPanelCard(title: "Controls", eyebrow: "Input") {
                    VStack(alignment: .leading, spacing: 18) {
                        PickerRow(title: "Global hotkey") {
                            Picker("Global hotkey", selection: Binding(
                                get: { preferences.hotkeyPreset },
                                set: { appController.selectHotkeyPreset($0) }
                            )) {
                                ForEach(GlobalHotkey.Preset.allCases) { preset in
                                    Text(preset.displayName).tag(preset)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                        }

                        Divider()

                        PickerRow(title: "Default read mode") {
                            Picker("Default read mode", selection: Binding(
                                get: { preferences.textCaptureMode },
                                set: { appController.selectCaptureMode($0) }
                            )) {
                                ForEach(TextCaptureMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }
                    }
                }

                ControlPanelCard(title: "Permissions", eyebrow: "System") {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Selected-text capture uses Accessibility first, then a clipboard-preserving copy fallback. Depending on macOS, the hotkey or fallback copy path may also rely on Input Monitoring.")
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .foregroundStyle(ControlPanelTheme.secondaryText)

                        HStack(spacing: 10) {
                            Button("Open Accessibility Settings") {
                                appController.openAccessibilitySettings()
                            }
                            .buttonStyle(ControlPanelSecondaryButtonStyle())

                            Button("Open Input Monitoring Settings") {
                                appController.openInputMonitoringSettings()
                            }
                            .buttonStyle(ControlPanelSecondaryButtonStyle())
                        }

                        Button("Reset Control Panel Position") {
                            appController.resetControlPanelFrame()
                        }
                        .buttonStyle(ControlPanelSecondaryButtonStyle())
                    }
                }
            }
            .padding(24)
        }
        .background(ControlPanelTheme.canvas)
        .preferredColorScheme(currentPreferences.usesDarkControlPanel ? .dark : .light)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Living TTS")
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundStyle(ControlPanelTheme.primaryText)

            Text("Advanced settings for how the native control panel behaves on your desktop.")
                .font(.system(size: 14, weight: .regular, design: .rounded))
                .foregroundStyle(ControlPanelTheme.secondaryText)
        }
        .padding(.bottom, 4)
    }
}

private struct ToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.primaryText)

                Text(detail)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

private struct PickerRow<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(ControlPanelTheme.primaryText)

            content
        }
    }
}
