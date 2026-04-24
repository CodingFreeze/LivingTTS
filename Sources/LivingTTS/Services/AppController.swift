import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class AppController {
    private let hotkeyService: GlobalHotkeyService
    private let textCaptureService: TextCaptureService
    private let textCleaningService: TextCleaningService
    private var ttsBackend: TTSBackend
    private weak var miniPlayerPresenter: MiniPlayerPresenting?
    private var hotkeyObserver: NSObjectProtocol?
    private var captureTask: Task<Void, Never>?

    let preferences: AppPreferences

    var playbackState: PlaybackState = .idle
    var statusMessage = "Hotkey is ready."
    var hotkeyRegistrationError: String?
    var lastCapturedPreview: String?
    var lastCleanedPreview: String?
    var speechProgress: SpeechProgress?
    var availableVoices: [VoiceOption] = []
    var currentCaptureSourceLabel: String?

    private var currentCleanedText: CleanedText?

    init(
        preferences: AppPreferences,
        hotkeyService: GlobalHotkeyService,
        textCaptureService: TextCaptureService,
        textCleaningService: TextCleaningService,
        ttsBackend: TTSBackend
    ) {
        self.preferences = preferences
        self.hotkeyService = hotkeyService
        self.textCaptureService = textCaptureService
        self.textCleaningService = textCleaningService
        self.ttsBackend = ttsBackend

        configureBackendCallbacks()

        hotkeyObserver = NotificationCenter.default.addObserver(
            forName: GlobalHotkeyService.didPressHotkeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.readSelectedText()
            }
        }

        start()
    }

    var playPauseLabel: String {
        switch playbackState {
        case .speaking:
            "Pause"
        case .paused:
            "Resume"
        case .capturing, .cleaning, .preparingSpeech:
            "Working…"
        default:
            "Play"
        }
    }

    var currentBackendSpeedRange: ClosedRange<Double> {
        ttsBackend.supportedSpeedRange
    }

    var currentVoiceDisplayName: String {
        if let voice = selectedVoiceOption?.displayName {
            return voice
        }
        return preferences.preferredVoiceName
    }

    var currentVoiceSubtitle: String? {
        selectedVoiceOption?.subtitle
    }

    func start() {
        loadAvailableVoices()
        syncBackendConfiguration()
        registerGlobalHotkey()
    }

    func attachMiniPlayer(_ presenter: MiniPlayerPresenting) {
        miniPlayerPresenter = presenter
        presenter.updatePinning(isPinned: preferences.keepsMiniPlayerPinned)
        updateMiniPlayerVisibility()
    }

    func readSelectedText() {
        readText(mode: preferences.textCaptureMode)
    }

    func readSelection() {
        readText(mode: .selectedText)
    }

    func readFromCursor() {
        readText(mode: .cursorToEnd)
    }

    func showMiniPlayer() {
        miniPlayerPresenter?.show()
    }

    func openAccessibilitySettings() {
        openSystemSettingsPane("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func openInputMonitoringSettings() {
        openSystemSettingsPane("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    private func readText(mode: TextCaptureMode) {
        captureTask?.cancel()
        playbackState = .capturing
        statusMessage = playbackState.statusLabel
        updateMiniPlayerVisibility()

        captureTask = Task { @MainActor [weak self] in
            guard let self else { return }

            do {
                let capturedText = try await textCaptureService.captureText(mode: mode)
                guard !Task.isCancelled else { return }

                lastCapturedPreview = preview(for: capturedText.rawText)
                currentCaptureSourceLabel = capturedText.source.displayName

                playbackState = .cleaning
                statusMessage = playbackState.statusLabel

                let cleanedText = textCleaningService.clean(capturedText)
                guard !Task.isCancelled else { return }

                currentCleanedText = cleanedText
                lastCleanedPreview = preview(for: cleanedText.spokenText)
                syncBackendConfiguration()
                ttsBackend.startPlayback(cleanedText, configuration: currentSpeechConfiguration())
                updateMiniPlayerVisibility()
            } catch is CancellationError {
                if playbackState == .capturing || playbackState == .cleaning || playbackState == .preparingSpeech {
                    playbackState = .idle
                    statusMessage = playbackState.statusLabel
                    updateMiniPlayerVisibility()
                }
            } catch {
                currentCleanedText = nil
                speechProgress = nil
                lastCleanedPreview = nil
                playbackState = .error(error.localizedDescription)
                statusMessage = error.localizedDescription
                updateMiniPlayerVisibility()
            }
        }
    }

    func togglePlayback() {
        switch playbackState {
        case .speaking:
            ttsBackend.pause()
        case .paused:
            ttsBackend.resume()
        case .idle, .error:
            if currentCleanedText != nil {
                restartCurrentText()
            } else {
                readSelectedText()
            }
        case .capturing, .cleaning, .preparingSpeech:
            break
        }
    }

    func stopPlayback() {
        captureTask?.cancel()
        captureTask = nil
        ttsBackend.stop()
        currentCleanedText = nil
        speechProgress = nil
        playbackState = .idle
        statusMessage = "Stopped."
        updateMiniPlayerVisibility()
    }

    func selectVoice(identifier: String) {
        preferences.preferredVoiceIdentifier = identifier
        if let option = availableVoices.first(where: { $0.id == identifier }) {
            preferences.preferredVoiceName = option.displayName
        }
        syncBackendConfiguration()
    }

    func selectSpeed(_ multiplier: Double) {
        preferences.speechRateMultiplier = clampedSpeed(multiplier)
        syncBackendConfiguration()
    }

    func selectCaptureMode(_ mode: TextCaptureMode) {
        preferences.textCaptureMode = mode
    }

    func selectHotkeyPreset(_ preset: GlobalHotkey.Preset) {
        preferences.hotkeyPreset = preset
        registerGlobalHotkey()
    }

    func selectBackend(_ backend: AppPreferences.Backend) {
        guard preferences.selectedBackend != backend else { return }

        preferences.selectedBackend = backend
        let shouldResume = playbackState.isSpeakingLike
        let existingText = currentCleanedText

        ttsBackend.stop()
        ttsBackend = TTSBackendFactory.makeBackend(for: backend)
        configureBackendCallbacks()
        preferences.speechRateMultiplier = clampedSpeed(preferences.speechRateMultiplier)
        loadAvailableVoices()
        syncBackendConfiguration()

        if shouldResume, let existingText {
            ttsBackend.startPlayback(existingText, configuration: currentSpeechConfiguration())
        }
    }

    func setMiniPlayerPinned(_ isPinned: Bool) {
        preferences.keepsMiniPlayerPinned = isPinned
        miniPlayerPresenter?.updatePinning(isPinned: isPinned)
        updateMiniPlayerVisibility()
    }

    func setShowsFloatingPlayerOnStart(_ shouldShow: Bool) {
        preferences.showsFloatingPlayerOnStart = shouldShow
        updateMiniPlayerVisibility()
    }

    private func restartCurrentText() {
        guard let currentCleanedText else { return }
        syncBackendConfiguration()
        ttsBackend.startPlayback(currentCleanedText, configuration: currentSpeechConfiguration())
    }

    private func currentSpeechConfiguration() -> SpeechConfiguration {
        SpeechConfiguration(
            speedMultiplier: clampedSpeed(preferences.speechRateMultiplier),
            voiceIdentifier: preferences.preferredVoiceIdentifier,
            shouldPrewarm: true
        )
    }

    private func clampedSpeed(_ multiplier: Double) -> Double {
        min(max(multiplier, ttsBackend.supportedSpeedRange.lowerBound), ttsBackend.supportedSpeedRange.upperBound)
    }

    private var selectedVoiceOption: VoiceOption? {
        guard let identifier = preferences.preferredVoiceIdentifier else {
            return nil
        }

        return availableVoices.first(where: { $0.id == identifier })
    }

    private func configureBackendCallbacks() {
        ttsBackend.playbackStateDidChange = { [weak self] state in
            guard let self else { return }
            self.playbackState = state
            self.statusMessage = state.statusLabel

            if case .idle = state, !self.preferences.keepsMiniPlayerPinned {
                self.currentCleanedText = nil
            }

            self.updateMiniPlayerVisibility()
        }

        ttsBackend.progressDidChange = { [weak self] progress in
            guard let self else { return }
            self.speechProgress = progress
            self.updateMiniPlayerVisibility()
        }
    }

    private func loadAvailableVoices() {
        availableVoices = ttsBackend.availableVoices()

        if let preferredIdentifier = preferences.preferredVoiceIdentifier,
           let option = availableVoices.first(where: { $0.id == preferredIdentifier }) {
            preferences.preferredVoiceName = option.displayName
            return
        }

        if let preferred = availableVoices.first {
            preferences.preferredVoiceIdentifier = preferred.id
            preferences.preferredVoiceName = preferred.displayName
        }
    }

    private func syncBackendConfiguration() {
        let configuration = currentSpeechConfiguration()
        ttsBackend.updateConfiguration(configuration)
        ttsBackend.prepareForPlayback(configuration: configuration)
    }

    private func registerGlobalHotkey() {
        do {
            try hotkeyService.register(preferences.globalHotkey)
            hotkeyRegistrationError = nil
            statusMessage = "Hotkey \(preferences.hotkeyDisplay) is active."
        } catch {
            hotkeyRegistrationError = error.localizedDescription
            statusMessage = "Hotkey registration failed."
        }
    }

    private func updateMiniPlayerVisibility() {
        guard let miniPlayerPresenter else { return }

        miniPlayerPresenter.updatePinning(isPinned: preferences.keepsMiniPlayerPinned)

        let shouldShow = preferences.keepsMiniPlayerPinned ||
            (preferences.showsFloatingPlayerOnStart && (
                playbackState == .capturing ||
                playbackState == .cleaning ||
                playbackState == .preparingSpeech ||
                playbackState.isSpeakingLike
            ))

        if shouldShow {
            miniPlayerPresenter.show()
        } else {
            miniPlayerPresenter.hide()
        }
    }

    private func preview(for text: String) -> String {
        let collapsed = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if collapsed.count <= 140 {
            return collapsed
        }

        return String(collapsed.prefix(137)) + "..."
    }

    private func openSystemSettingsPane(_ rawURL: String) {
        guard let url = URL(string: rawURL) else { return }
        NSWorkspace.shared.open(url)
    }

}
