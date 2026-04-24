import Foundation

@MainActor
protocol MiniPlayerPresenting: AnyObject {
    func show()
    func hide()
    func updatePinning(isPinned: Bool)
}
