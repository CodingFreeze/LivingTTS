import AppKit
import SwiftUI

@MainActor
final class MiniPlayerPanelController: NSObject, MiniPlayerPresenting {
    private let panel: NSPanel

    init(appController: AppController) {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 430, height: 230),
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        super.init()

        panel.title = AppConfig.displayName
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.animationBehavior = .utilityWindow

        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true

        panel.contentView = NSHostingView(rootView: MiniPlayerPanelView(appController: appController))
        panel.orderOut(nil)
    }

    func show() {
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    func updatePinning(isPinned: Bool) {
        panel.level = isPinned ? .statusBar : .floating
    }
}
