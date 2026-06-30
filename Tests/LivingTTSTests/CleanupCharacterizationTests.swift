import XCTest
import AppKit
import SwiftUI
@testable import LivingTTS

/// Backfill characterization tests for the cleanup commit at main/f5282a0.
///
/// These tests target three refactors that the five pre-existing tests do NOT cover:
///
///   REDUNDANT-01 — removed the redundant `window.setContentSize(NSSize(760,560))` call
///                   in LivingTTSApp.swift. The NSWindow init already establishes 760×560
///                   via its `contentRect:` parameter.
///
///   COMPLEX-02   — SystemTTSBackend.preferredEnglishVoiceNames changed from a computed
///                   instance `var` to a `private static let`. The set contents are identical
///                   in both versions.
///
///   DUP-01       — badge text/color logic deduped from inline switch arms in
///                   MenuBarMenuView and MiniPlayerPanelView into the shared static helper
///                   ControlPanelTheme.badgeDescriptor(for:).
final class CleanupCharacterizationTests: XCTestCase {

    // MARK: - REDUNDANT-01: Window content size

    /// Proves that NSWindow initialized with `contentRect: NSRect(0, 0, 760, 560)` already
    /// reports `contentSize == (760, 560)`, so the removed `setContentSize` call was a no-op.
    ///
    /// NOTE: `LivingTTSApp` is `@main` and its `controlPanelWindow` is `private`; the struct
    /// cannot be instantiated from the test target. This test validates the AppKit invariant
    /// the refactor relies on using the same NSWindow init parameters as the app.
    @MainActor
    func testWindowContentSizeIsSetByContentRect() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        // NSWindow has no contentSize getter; recover the content rect from the frame.
        let contentRect = window.contentRect(forFrameRect: window.frame)
        XCTAssertEqual(contentRect.width, 760,
                       "contentRect width 760 should be preserved after init")
        XCTAssertEqual(contentRect.height, 560,
                       "contentRect height 560 should be preserved after init")
    }

    /// Proves the removed call is a genuine no-op: calling setContentSize with the same
    /// 760×560 that the contentRect already establishes leaves the content rect unchanged.
    @MainActor
    func testRedundantSetContentSizeIsNoOp() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        // This is exactly the line removed by REDUNDANT-01.
        window.setContentSize(NSSize(width: 760, height: 560))
        let contentRect = window.contentRect(forFrameRect: window.frame)
        XCTAssertEqual(contentRect.width, 760)
        XCTAssertEqual(contentRect.height, 560)
    }

    // MARK: - COMPLEX-02: preferredEnglishVoiceNames

    /// A/B (automated — behavioral): verifies that SystemTTSBackend.availableVoices() compiles
    /// and executes without crashing on both the pre-cleanup (main~1) and cleaned branches,
    /// and returns well-formed VoiceOption values.
    ///
    /// Direct set-content comparison is not possible because `preferredEnglishVoiceNames` is
    /// `private` in both versions (instance var pre-cleanup, static let post-cleanup). The set
    /// contents are confirmed equivalent by source-level inspection of both revisions: both
    /// contain exactly {ava, allison, samantha, tom, daniel, serena, jamie, zoe}.
    ///
    /// Changing from a computed instance var to a static let is behavior-preserving: the set is
    /// constructed once and reused rather than being reallocated on every voiceRank() call, but
    /// the membership (and therefore voice sorting order) is identical.
    @MainActor
    func testSystemTTSBackendAvailableVoicesIsCallable() {
        let backend = SystemTTSBackend()
        let voices = backend.availableVoices()
        // Voice count varies by system; we only assert structural correctness.
        for voice in voices {
            XCTAssertFalse(voice.id.isEmpty,
                           "Every VoiceOption returned by availableVoices() must have a non-empty id")
            XCTAssertFalse(voice.displayName.isEmpty,
                           "Every VoiceOption returned by availableVoices() must have a non-empty displayName")
        }
    }

    // MARK: - DUP-01: ControlPanelTheme.badgeDescriptor(for:)

    /// A/B status: automated on cleaned branch (badgeDescriptor exists post-cleanup).
    /// Pre-cleanup comparison: "reasoned-from-pre-cleanup-source".
    ///
    /// Both MenuBarMenuView and MiniPlayerPanelView in main~1 (cdc6585) had identical inline
    /// `badgeText` and `badgePalette` computed vars. Each produced the following mapping:
    ///
    ///   idle                         → ("Ready",           accentGreenFill,  accentGreenText)
    ///   capturing/cleaning/preparing → ("Working",         accentYellowFill, accentYellowText)
    ///   speaking                     → ("Reading",         accentBlueFill,   accentBlueText)
    ///   paused                       → ("Paused",          accentBlueFill,   accentBlueText)
    ///   error                        → ("Needs Attention", accentRedFill,    accentRedText)
    ///
    /// The tests below assert that badgeDescriptor(for:) produces exactly this mapping.

    func testBadgeDescriptorIdle() {
        let d = ControlPanelTheme.badgeDescriptor(for: .idle)
        XCTAssertEqual(d.text, "Ready")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentGreenFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentGreenText)
    }

    func testBadgeDescriptorCapturing() {
        let d = ControlPanelTheme.badgeDescriptor(for: .capturing)
        XCTAssertEqual(d.text, "Working")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentYellowFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentYellowText)
    }

    func testBadgeDescriptorCleaning() {
        let d = ControlPanelTheme.badgeDescriptor(for: .cleaning)
        XCTAssertEqual(d.text, "Working")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentYellowFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentYellowText)
    }

    func testBadgeDescriptorPreparingSpeech() {
        let d = ControlPanelTheme.badgeDescriptor(for: .preparingSpeech)
        XCTAssertEqual(d.text, "Working")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentYellowFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentYellowText)
    }

    func testBadgeDescriptorSpeaking() {
        let d = ControlPanelTheme.badgeDescriptor(for: .speaking)
        XCTAssertEqual(d.text, "Reading")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentBlueFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentBlueText)
    }

    func testBadgeDescriptorPaused() {
        let d = ControlPanelTheme.badgeDescriptor(for: .paused)
        XCTAssertEqual(d.text, "Paused")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentBlueFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentBlueText)
    }

    func testBadgeDescriptorError() {
        let d = ControlPanelTheme.badgeDescriptor(for: .error("any message"))
        XCTAssertEqual(d.text, "Needs Attention")
        XCTAssertEqual(d.fill, ControlPanelTheme.accentRedFill)
        XCTAssertEqual(d.foreground, ControlPanelTheme.accentRedText)
    }
}
