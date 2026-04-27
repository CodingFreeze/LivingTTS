import AppKit
import ApplicationServices
import Carbon
import CoreGraphics
import Foundation

enum TextCaptureError: LocalizedError {
    case accessibilityPermissionRequired
    case postEventPermissionRequired
    case noSelectedText
    case clipboardCopyFailed
    case clipboardTimedOut

    var errorDescription: String? {
        switch self {
        case .accessibilityPermissionRequired:
            "Living TTS needs Accessibility access to read selected text. Enable it in System Settings > Privacy & Security > Accessibility, then relaunch the app."
        case .postEventPermissionRequired:
            "Living TTS needs Input Monitoring permission for the copy fallback path. Enable it in System Settings > Privacy & Security > Input Monitoring, then relaunch the app."
        case .noSelectedText:
            "No selected text was found in the focused app."
        case .clipboardCopyFailed:
            "Living TTS could not trigger the clipboard copy fallback."
        case .clipboardTimedOut:
            "Clipboard fallback timed out before selected text became available."
        }
    }
}

private struct PasteboardSnapshot {
    struct Item {
        let dataByType: [NSPasteboard.PasteboardType: Data]
    }

    let items: [Item]

    static func capture(from pasteboard: NSPasteboard) -> PasteboardSnapshot {
        let items: [Item] = pasteboard.pasteboardItems?.map { item in
            let dataByType = Dictionary(uniqueKeysWithValues: item.types.compactMap { type in
                item.data(forType: type).map { (type, $0) }
            })
            return Item(dataByType: dataByType)
        } ?? []

        return PasteboardSnapshot(items: items)
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()

        guard !items.isEmpty else { return }

        let restoredItems = items.map { snapshot in
            let item = NSPasteboardItem()
            for (type, data) in snapshot.dataByType {
                item.setData(data, forType: type)
            }
            return item
        }

        pasteboard.writeObjects(restoredItems)
    }
}

private struct AccessibilityTextNode {
    let element: AXUIElement
    let text: String
}

@MainActor
final class SystemTextCaptureService: TextCaptureService {
    private let pasteboard: NSPasteboard
    private let maximumPointerCaptureCharacters = 120_000

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    func captureText(mode: TextCaptureMode) async throws -> CapturedText {
        guard isAccessibilityTrusted(prompt: false) else {
            throw TextCaptureError.accessibilityPermissionRequired
        }

        if let accessibilityText = captureSelectedTextViaAccessibility(), !accessibilityText.isEmpty {
            return CapturedText(rawText: accessibilityText, source: .accessibilitySelection)
        }

        if mode == .cursorToEnd,
           let cursorText = captureFromCursorToEndViaAccessibility(),
           !cursorText.isEmpty {
            return CapturedText(rawText: cursorText, source: .accessibilityCursorToEnd)
        }

        if mode == .cursorToEnd,
           let pointerText = captureFromPointerToEndViaAccessibility(),
           !pointerText.isEmpty {
            return CapturedText(rawText: pointerText, source: .accessibilityPointerToEnd)
        }

        guard mode == .selectedText else {
            throw TextCaptureError.noSelectedText
        }

        if let clipboardText = try await captureViaClipboardFallback(), !clipboardText.isEmpty {
            return CapturedText(rawText: clipboardText, source: .clipboardFallback)
        }

        throw TextCaptureError.noSelectedText
    }

    private func isAccessibilityTrusted(prompt: Bool) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    private func focusedAccessibilityElement() -> AXUIElement? {
        let systemWideElement = AXUIElementCreateSystemWide()
        var focusedElementValue: CFTypeRef?

        let focusedStatus = AXUIElementCopyAttributeValue(
            systemWideElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElementValue
        )

        guard focusedStatus == .success,
              let focusedElementValue,
              CFGetTypeID(focusedElementValue) == AXUIElementGetTypeID() else {
            return nil
        }

        return unsafeDowncast(focusedElementValue, to: AXUIElement.self)
    }

    private func captureSelectedTextViaAccessibility() -> String? {
        guard let focusedElement = focusedAccessibilityElement() else {
            return nil
        }

        var selectedTextValue: CFTypeRef?

        let selectedStatus = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXSelectedTextAttribute as CFString,
            &selectedTextValue
        )

        guard selectedStatus == .success,
              let selectedText = selectedTextValue as? String else {
            return nil
        }

        return selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func captureFromCursorToEndViaAccessibility() -> String? {
        guard let focusedElement = focusedAccessibilityElement(),
              let fullText = focusedElementStringValue(focusedElement),
              !fullText.isEmpty,
              let selectedRange = focusedElementSelectedRange(focusedElement) else {
            return nil
        }

        let nsText = fullText as NSString
        let start = min(max(selectedRange.location + selectedRange.length, 0), nsText.length)
        let remainingLength = nsText.length - start
        guard remainingLength > 0 else {
            return nil
        }

        return nsText
            .substring(with: NSRange(location: start, length: remainingLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func captureFromPointerToEndViaAccessibility() -> String? {
        guard let hitElement = accessibilityElementAtCurrentPointer() else {
            return nil
        }

        let rootElement = readableRootElement(startingAt: hitElement)
        var nodes: [AccessibilityTextNode] = []
        collectReadableTextNodes(from: rootElement, into: &nodes)

        guard !nodes.isEmpty else {
            return nil
        }

        let targetTexts = Set(readableTexts(from: hitElement))
        let startIndex = nodes.firstIndex { node in
            CFEqual(node.element, hitElement) || targetTexts.contains(node.text)
        } ?? 0

        let text = nodes[startIndex...]
            .map(\.text)
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else {
            return nil
        }

        return String(text.prefix(maximumPointerCaptureCharacters))
    }

    private func accessibilityElementAtCurrentPointer() -> AXUIElement? {
        let systemWideElement = AXUIElementCreateSystemWide()
        let mouseLocation = NSEvent.mouseLocation
        let screenMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? mouseLocation.y
        var element: AXUIElement?

        let status = AXUIElementCopyElementAtPosition(
            systemWideElement,
            Float(mouseLocation.x),
            Float(screenMaxY - mouseLocation.y),
            &element
        )

        guard status == .success else {
            return nil
        }

        return element
    }

    private func readableRootElement(startingAt element: AXUIElement) -> AXUIElement {
        var current = element
        var best = element

        while let parent = parentElement(of: current) {
            if let role = stringAttribute(kAXRoleAttribute, from: parent),
               preferredPointerRootRoles.contains(role) {
                best = parent
            }

            if let role = stringAttribute(kAXRoleAttribute, from: parent),
               stopPointerRootRoles.contains(role) {
                break
            }

            current = parent
        }

        return best
    }

    private func collectReadableTextNodes(from element: AXUIElement, into nodes: inout [AccessibilityTextNode]) {
        if nodes.count >= 2_000 {
            return
        }

        for text in readableTexts(from: element) where !text.isEmpty {
            if nodes.last?.text != text {
                nodes.append(AccessibilityTextNode(element: element, text: text))
            }
        }

        for child in childElements(of: element) {
            collectReadableTextNodes(from: child, into: &nodes)
        }
    }

    private func readableTexts(from element: AXUIElement) -> [String] {
        let role = stringAttribute(kAXRoleAttribute, from: element)
        let isReadableRole = role.map(readableTextRoles.contains) ?? false
        let rawValues = [
            stringAttribute(kAXValueAttribute, from: element),
            stringAttribute(kAXTitleAttribute, from: element),
            stringAttribute(kAXDescriptionAttribute, from: element)
        ]

        return rawValues
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { text in
                guard !text.isEmpty else { return false }
                if isReadableRole { return true }
                return text.count >= 24 && !text.contains("\n\n\n")
            }
    }

    private func childElements(of element: AXUIElement) -> [AXUIElement] {
        var childCount: CFIndex = 0
        guard AXUIElementGetAttributeValueCount(element, kAXChildrenAttribute as CFString, &childCount) == .success,
              childCount > 0 else {
            return []
        }

        var values: CFArray?
        let status = AXUIElementCopyAttributeValues(
            element,
            kAXChildrenAttribute as CFString,
            0,
            min(childCount, 2_000),
            &values
        )

        guard status == .success,
              let childElements = values as? [AXUIElement] else {
            return []
        }

        return childElements
    }

    private func parentElement(of element: AXUIElement) -> AXUIElement? {
        var parentValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            element,
            kAXParentAttribute as CFString,
            &parentValue
        )

        guard status == .success,
              let parentValue,
              CFGetTypeID(parentValue) == AXUIElementGetTypeID() else {
            return nil
        }

        return unsafeDowncast(parentValue, to: AXUIElement.self)
    }

    private func stringAttribute(_ attribute: String, from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            element,
            attribute as CFString,
            &value
        )

        guard status == .success else {
            return nil
        }

        return value as? String
    }

    private func focusedElementStringValue(_ focusedElement: AXUIElement) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXValueAttribute as CFString,
            &value
        )

        guard status == .success else {
            return nil
        }

        return value as? String
    }

    private func focusedElementSelectedRange(_ focusedElement: AXUIElement) -> NSRange? {
        var selectedRangeValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXSelectedTextRangeAttribute as CFString,
            &selectedRangeValue
        )

        guard status == .success,
              let selectedRangeValue,
              CFGetTypeID(selectedRangeValue) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = unsafeDowncast(selectedRangeValue, to: AXValue.self)
        var range = CFRange()
        guard AXValueGetValue(axValue, .cfRange, &range) else {
            return nil
        }

        return NSRange(location: range.location, length: range.length)
    }

    private func captureViaClipboardFallback() async throws -> String? {
        let snapshot = PasteboardSnapshot.capture(from: pasteboard)
        let initialChangeCount = pasteboard.changeCount

        try postCopyShortcut()

        defer {
            snapshot.restore(to: pasteboard)
        }

        for _ in 0..<8 {
            try await Task.sleep(for: .milliseconds(80))

            guard pasteboard.changeCount != initialChangeCount else {
                continue
            }

            if let copiedString = pasteboard.string(forType: .string)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !copiedString.isEmpty {
                return copiedString
            }
        }

        throw TextCaptureError.clipboardTimedOut
    }

    private func postCopyShortcut() throws {
        guard ensurePostEventAccess() else {
            throw TextCaptureError.postEventPermissionRequired
        }

        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false) else {
            throw TextCaptureError.clipboardCopyFailed
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    private func ensurePostEventAccess() -> Bool {
        if CGPreflightPostEventAccess() {
            return true
        }

        return CGRequestPostEventAccess()
    }

    private var preferredPointerRootRoles: Set<String> {
        [
            "AXWebArea",
            "AXScrollArea",
            "AXTextArea",
            "AXDocument",
            "AXGroup"
        ]
    }

    private var stopPointerRootRoles: Set<String> {
        [
            "AXWindow",
            "AXApplication"
        ]
    }

    private var readableTextRoles: Set<String> {
        [
            "AXStaticText",
            "AXHeading",
            "AXParagraph",
            "AXTextArea",
            "AXTextField",
            "AXLink"
        ]
    }
}
