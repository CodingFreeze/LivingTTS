import Foundation

@MainActor
protocol TextCaptureService {
    func captureText(mode: TextCaptureMode) async throws -> CapturedText
}
