import XCTest
@testable import LivingTTS

final class LivingTTSTests: XCTestCase {
    func testDefaultPreferences() {
        let suiteName = "LivingTTS-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let preferences = AppPreferences(defaults: defaults)

        XCTAssertEqual(preferences.selectedBackend, .system)
        XCTAssertEqual(preferences.speechRateMultiplier, 1.25)
        XCTAssertNil(preferences.preferredVoiceIdentifier)
        XCTAssertEqual(preferences.preferredVoiceName, "System Default")
        XCTAssertEqual(preferences.hotkeyPreset, .controlOptionR)
        XCTAssertEqual(preferences.globalHotkey, .default)
        XCTAssertEqual(preferences.hotkeyDisplay, "Control + Option + R")
        XCTAssertTrue(preferences.showsFloatingPlayerOnStart)
        XCTAssertFalse(preferences.keepsMiniPlayerPinned)
        XCTAssertTrue(preferences.showsControlPanelOnLaunch)
        XCTAssertFalse(preferences.usesDarkControlPanel)
        XCTAssertEqual(preferences.textCaptureMode, .cursorToEnd)
    }

    func testMarkdownCleaningRemovesFormattingNoise() {
        let cleaner = MarkdownTextCleaningService()
        let cleaned = cleaner.clean(
            CapturedText(
                rawText: """
                ## Summary

                - Visit [OpenAI](https://openai.com) for details. 
                - Use `swift build` before running.

                ```swift
                print("Hello")
                ```

                Final answer 😊
                """,
                source: .manualPaste
            )
        )

        XCTAssertTrue(cleaned.spokenText.contains("Summary."))
        XCTAssertTrue(cleaned.spokenText.contains("Visit OpenAI for details."))
        XCTAssertTrue(cleaned.spokenText.contains("Use swift build before running."))
        XCTAssertTrue(cleaned.spokenText.contains("Code example omitted."))
        XCTAssertFalse(cleaned.spokenText.contains("https://"))
        XCTAssertFalse(cleaned.spokenText.contains("```"))
        XCTAssertFalse(cleaned.spokenText.contains("😊"))
    }

    func testMarkdownCleaningStripsEmphasisListsAndCitations() {
        let cleaner = MarkdownTextCleaningService()
        let cleaned = cleaner.clean(
            CapturedText(
                rawText: """
                1. **Bold** and _italic_ and *also italic* text.
                2. A claim with a citation [1] and another 【ref】.

                ---

                (Source: example.com) trailing note.
                """,
                source: .manualPaste
            )
        )

        let spoken = cleaned.spokenText
        XCTAssertTrue(spoken.contains("Bold and italic and also italic text."))
        XCTAssertFalse(spoken.contains("**"))
        XCTAssertFalse(spoken.contains("_"))
        XCTAssertFalse(spoken.contains("[1]"))
        XCTAssertFalse(spoken.contains("【ref】"))
        XCTAssertFalse(spoken.contains("---"))
        XCTAssertFalse(spoken.contains("Source:"))
        XCTAssertFalse(spoken.contains("1."))
    }

    @MainActor
    func testVoxtralLocalExposesMultiplePresetVoices() {
        let backend = VoxtralLocalTTSBackend()
        let voices = backend.availableVoices()

        XCTAssertEqual(voices.map(\.id), [
            "casual_male",
            "cheerful_female",
            "neutral_female",
            "neutral_male",
            "pt_male"
        ])
    }

    @MainActor
    func testQwenLocalExposesCustomVoiceSpeakers() {
        let backend = QwenLocalTTSBackend()
        let voices = backend.availableVoices()

        XCTAssertEqual(voices.map(\.id), [
            "aiden",
            "ryan",
            "serena",
            "vivian",
            "uncle_fu",
            "dylan",
            "eric",
            "ono_anna",
            "sohee"
        ])
    }
}
