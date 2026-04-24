import SwiftUI

struct MiniPlayerPanelView: View {
    let appController: AppController

    private let allSpeedOptions: [Double] = [0.75, 1.0, 1.25, 1.5, 2.0, 3.0, 4.0]

    var body: some View {
        @Bindable var preferences = appController.preferences
        let speedOptions = allSpeedOptions.filter { appController.currentBackendSpeedRange.contains($0) }

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Living TTS")
                        .font(.headline)
                    Text(appController.statusMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    appController.setMiniPlayerPinned(!preferences.keepsMiniPlayerPinned)
                } label: {
                    Image(systemName: preferences.keepsMiniPlayerPinned ? "pin.fill" : "pin")
                }
                .buttonStyle(.plain)
                .help(preferences.keepsMiniPlayerPinned ? "Unpin mini-player" : "Pin mini-player")
            }

            if let progress = appController.speechProgress {
                HStack {
                    Text(progress.progressLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let source = appController.currentCaptureSourceLabel {
                        Text(source)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                ProgressView(value: Double(progress.currentSegmentIndex + 1), total: Double(progress.totalSegments))
                    .controlSize(.small)
            }

            if let preview = appController.speechProgress?.currentPreview ?? appController.lastCleanedPreview ?? appController.lastCapturedPreview {
                Text(preview)
                    .font(.body)
                    .lineLimit(3)
            }

            HStack(spacing: 10) {
                Button(appController.playPauseLabel) {
                    appController.togglePlayback()
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(appController.playbackState == .capturing || appController.playbackState == .cleaning || appController.playbackState == .preparingSpeech)

                Button("Stop") {
                    appController.stopPlayback()
                }

                Spacer()

                Toggle(isOn: Binding(
                    get: { preferences.showsFloatingPlayerOnStart },
                    set: { appController.setShowsFloatingPlayerOnStart($0) }
                )) {
                    Text("Auto-show")
                        .font(.caption)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            HStack(spacing: 14) {
                Picker("Speed", selection: Binding(
                    get: { preferences.speechRateMultiplier },
                    set: { appController.selectSpeed($0) }
                )) {
                    ForEach(speedOptions, id: \.self) { option in
                        Text(String(format: "%.2fx", option)).tag(option)
                    }
                }
                .frame(maxWidth: 110)

                Picker("Voice", selection: Binding(
                    get: { preferences.preferredVoiceIdentifier ?? appController.availableVoices.first?.id ?? "" },
                    set: { appController.selectVoice(identifier: $0) }
                )) {
                    ForEach(appController.availableVoices) { voice in
                        Text(voice.displayName).tag(voice.id)
                    }
                }
                .frame(maxWidth: 170)

                Picker("Read", selection: Binding(
                    get: { preferences.textCaptureMode },
                    set: { appController.selectCaptureMode($0) }
                )) {
                    ForEach(TextCaptureMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .frame(maxWidth: 120)
            }

            HStack(spacing: 14) {
                Picker("Model", selection: Binding(
                    get: { preferences.selectedBackend },
                    set: { appController.selectBackend($0) }
                )) {
                    ForEach(AppPreferences.Backend.allCases) { backend in
                        Text(backend.displayName).tag(backend)
                    }
                }
                .frame(maxWidth: 120)
            }

            if let voiceSubtitle = appController.currentVoiceSubtitle {
                Text(voiceSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 430)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(8)
    }
}
