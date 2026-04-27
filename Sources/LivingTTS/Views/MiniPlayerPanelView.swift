import SwiftUI

struct MiniPlayerPanelView: View {
    let appController: AppController

    var body: some View {
        @Bindable var preferences = appController.preferences

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header(preferences: preferences)
                commandBar

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 24) {
                        readerColumn
                            .frame(minWidth: 390, idealWidth: 470, maxWidth: .infinity, alignment: .topLeading)

                        settingsColumn(preferences: preferences)
                            .frame(width: 360, alignment: .topLeading)
                    }

                    VStack(alignment: .leading, spacing: 24) {
                        readerColumn
                        settingsColumn(preferences: preferences)
                    }
                }

                footer
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(ControlPanelTheme.canvas)
        .frame(minWidth: 700, minHeight: 520)
        .preferredColorScheme(preferences.usesDarkControlPanel ? .dark : .light)
    }

    private func header(preferences: AppPreferences) -> some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text("Living TTS")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(ControlPanelTheme.primaryText)

                    statusBadge
                }

                Text("Read selected text or continue from the cursor with a visible stop control always in reach.")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 16)

            VStack(alignment: .trailing, spacing: 10) {
                HStack(spacing: 8) {
                    Button {
                        appController.setUsesDarkControlPanel(!preferences.usesDarkControlPanel)
                    } label: {
                        Label(preferences.usesDarkControlPanel ? "Dark" : "Light", systemImage: preferences.usesDarkControlPanel ? "moon.fill" : "sun.max")
                    }
                    .buttonStyle(ControlPanelHeaderButtonStyle(isActive: preferences.usesDarkControlPanel))
                    .help("Toggle control panel theme")

                    Button {
                        appController.setMiniPlayerPinned(!preferences.keepsMiniPlayerPinned)
                    } label: {
                        Label(preferences.keepsMiniPlayerPinned ? "Pinned" : "Floating", systemImage: preferences.keepsMiniPlayerPinned ? "pin.fill" : "macwindow")
                    }
                    .buttonStyle(ControlPanelHeaderButtonStyle(isActive: preferences.keepsMiniPlayerPinned))
                    .help(preferences.keepsMiniPlayerPinned ? "Panel stays above other apps" : "Floating panel can be covered by other apps")

                    Button {
                        appController.openSettingsWindow()
                    } label: {
                        Label("Settings", systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(ControlPanelHeaderButtonStyle(isActive: false))
                }

                Text(preferences.hotkeyDisplay)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(ControlPanelTheme.mutedSurface, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(ControlPanelTheme.border, lineWidth: 1)
                    )
            }
        }
    }

    private var commandBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                readSelectedButton
                readFromCursorButton

                Divider()
                    .frame(height: 30)

                playPauseButton
                stopButton

                Spacer(minLength: 12)

                silenceButton
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    readSelectedButton
                    readFromCursorButton
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    playPauseButton
                    stopButton
                    silenceButton
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .background(ControlPanelTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ControlPanelTheme.border, lineWidth: 1)
        )
    }

    private var readSelectedButton: some View {
        Button {
            appController.readSelection()
        } label: {
            Label("Read Selected", systemImage: "text.cursor")
        }
        .buttonStyle(ControlPanelPrimaryButtonStyle())
    }

    private var readFromCursorButton: some View {
        Button {
            appController.readFromCursor()
        } label: {
            Label("Read From Cursor", systemImage: "arrow.down.doc")
        }
        .buttonStyle(ControlPanelSecondaryButtonStyle())
    }

    private var playPauseButton: some View {
        Button {
            appController.togglePlayback()
        } label: {
            Label(appController.playPauseLabel, systemImage: playPauseIcon)
        }
        .buttonStyle(ControlPanelSecondaryButtonStyle())
        .disabled(!appController.canTogglePlayback)
    }

    private var stopButton: some View {
        Button {
            appController.stopPlayback()
        } label: {
            Label("Stop", systemImage: "stop.fill")
        }
        .buttonStyle(ControlPanelSecondaryButtonStyle())
        .disabled(!appController.canStopPlayback)
    }

    private var silenceButton: some View {
        Button {
            appController.stopPlayback()
        } label: {
            Label("Silence", systemImage: "speaker.slash.fill")
        }
        .buttonStyle(ControlPanelSecondaryButtonStyle())
        .disabled(!appController.canStopPlayback)
    }

    private var readerColumn: some View {
        VStack(alignment: .leading, spacing: 18) {
            currentSessionCard
            previewCard
        }
    }

    private var currentSessionCard: some View {
        ControlPanelCard(title: "Current Session", eyebrow: "Now") {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 18) {
                    SessionMetric(title: "Voice", value: appController.currentVoiceDisplayName)
                    SessionMetric(title: "Backend", value: appController.currentBackendDisplayName)
                    SessionMetric(title: "Status", value: appController.statusSummary)
                }

                Divider()

                if let progress = appController.speechProgress {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(progress.progressLabel)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(ControlPanelTheme.primaryText)

                            Spacer()

                            Text(appController.currentCaptureSourceLabel ?? "Current source")
                                .font(.system(size: 12, weight: .regular, design: .rounded))
                                .foregroundStyle(ControlPanelTheme.secondaryText)
                        }

                        ProgressView(
                            value: Double(progress.currentSegmentIndex + 1),
                            total: Double(progress.totalSegments)
                        )
                        .tint(ControlPanelTheme.primaryText)
                    }
                } else {
                    Text("No active read. Capture text from any app to populate this session.")
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundStyle(ControlPanelTheme.secondaryText)
                }
            }
        }
    }

    private var previewCard: some View {
        ControlPanelCard(title: "Captured Text", eyebrow: "Preview") {
            Text(appController.currentPreviewText ?? "The next captured passage appears here before playback starts.")
                .font(.system(size: 15, weight: .regular, design: .rounded))
                .lineSpacing(3)
                .foregroundStyle(appController.currentPreviewText == nil ? ControlPanelTheme.secondaryText : ControlPanelTheme.primaryText)
                .frame(maxWidth: .infinity, minHeight: 144, alignment: .topLeading)
                .padding(14)
                .background(ControlPanelTheme.mutedSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(ControlPanelTheme.border, lineWidth: 1)
                )
        }
    }

    private func settingsColumn(preferences: AppPreferences) -> some View {
        ControlPanelCard(title: "Voice and Capture", eyebrow: "Controls") {
            VStack(alignment: .leading, spacing: 18) {
                ControlRow(label: "Voice", detail: appController.currentVoiceSubtitle ?? "Preset voice for the next read.") {
                    ControlPanelMenuButton(title: appController.currentVoiceDisplayName, systemImage: "waveform") {
                        ForEach(appController.availableVoices) { voice in
                            Button {
                                appController.selectVoice(identifier: voice.id)
                            } label: {
                                Label(
                                    voice.displayName,
                                    systemImage: voice.id == preferences.preferredVoiceIdentifier ? "checkmark" : "waveform"
                                )
                            }
                        }
                    }
                }

                Divider()

                SpeedControlRow(
                    value: Binding(
                        get: { preferences.speechRateMultiplier },
                        set: { appController.selectSpeed($0) }
                    ),
                    label: preferences.speedLabel,
                    range: appController.currentBackendSpeedRange
                )

                Divider()

                ControlRow(label: "Backend", detail: "Choose the speech engine.") {
                    ControlPanelMenuButton(title: preferences.selectedBackend.displayName, systemImage: "speaker.wave.2") {
                        ForEach(AppPreferences.Backend.allCases) { backend in
                            Button {
                                appController.selectBackend(backend)
                            } label: {
                                Label(
                                    backend.displayName,
                                    systemImage: backend == preferences.selectedBackend ? "checkmark" : "speaker.wave.2"
                                )
                            }
                        }
                    }
                }

                Divider()

                ControlRow(label: "Read mode", detail: "Choose how text is captured.") {
                    ControlPanelMenuButton(title: preferences.textCaptureMode.displayName, systemImage: "text.viewfinder") {
                        ForEach(TextCaptureMode.allCases) { mode in
                            Button {
                                appController.selectCaptureMode(mode)
                            } label: {
                                Label(
                                    mode.displayName,
                                    systemImage: mode == preferences.textCaptureMode ? "checkmark" : "text.viewfinder"
                                )
                            }
                        }
                    }
                }

            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Text("Panel behavior and permission recovery are in Settings.")
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundStyle(ControlPanelTheme.secondaryText)

            Spacer()

            if appController.shouldHighlightPermissions || appController.hotkeyRegistrationError != nil {
                Button("Accessibility Settings") {
                    appController.openAccessibilitySettings()
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            }
        }
    }

    private var playPauseIcon: String {
        switch appController.playbackState {
        case .speaking:
            return "pause.fill"
        case .paused:
            return "play.fill"
        default:
            return "play.fill"
        }
    }

    private var statusBadge: some View {
        let palette = badgePalette
        return ControlPanelBadge(text: badgeText, fill: palette.fill, foreground: palette.foreground)
    }

    private var badgeText: String {
        switch appController.playbackState {
        case .idle:
            return "Ready"
        case .capturing, .cleaning, .preparingSpeech:
            return "Working"
        case .speaking:
            return "Reading"
        case .paused:
            return "Paused"
        case .error:
            return "Needs Attention"
        }
    }

    private var badgePalette: (fill: Color, foreground: Color) {
        switch appController.playbackState {
        case .idle:
            return (ControlPanelTheme.accentGreenFill, ControlPanelTheme.accentGreenText)
        case .capturing, .cleaning, .preparingSpeech:
            return (ControlPanelTheme.accentYellowFill, ControlPanelTheme.accentYellowText)
        case .speaking, .paused:
            return (ControlPanelTheme.accentBlueFill, ControlPanelTheme.accentBlueText)
        case .error:
            return (ControlPanelTheme.accentRedFill, ControlPanelTheme.accentRedText)
        }
    }
}

private struct SessionMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(ControlPanelTheme.secondaryText)

            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(ControlPanelTheme.primaryText)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ControlRow<Content: View>: View {
    let label: String
    let detail: String
    @ViewBuilder let content: Content

    init(label: String, detail: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.detail = detail
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(label)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.primaryText)

                Text(detail)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            content
        }
        .frame(minHeight: 52)
    }
}

private struct ControlPanelMenuButton<MenuContent: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: MenuContent

    init(title: String, systemImage: String, @ViewBuilder content: () -> MenuContent) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        Menu {
            content
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))

                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Spacer(minLength: 8)

                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(ControlPanelTheme.primaryText)
            .frame(width: 190, height: 38, alignment: .leading)
            .padding(.horizontal, 12)
            .background(ControlPanelTheme.controlFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(ControlPanelTheme.controlBorder, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
    }
}

private struct SpeedControlRow: View {
    @Binding var value: Double
    let label: String
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Speed")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(ControlPanelTheme.primaryText)

                    Text("Drag to adjust playback from 0.5x to 3x.")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(ControlPanelTheme.secondaryText)
                }

                Spacer()

                Text(label)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ControlPanelTheme.primaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(ControlPanelTheme.mutedSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(ControlPanelTheme.border, lineWidth: 1)
                    )
            }

            Slider(value: $value, in: range, step: 0.05) {
                Text("Speed")
            } minimumValueLabel: {
                Text(String(format: "%.1fx", range.lowerBound))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
            } maximumValueLabel: {
                Text(String(format: "%.0fx", range.upperBound))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
            }
        }
    }
}
