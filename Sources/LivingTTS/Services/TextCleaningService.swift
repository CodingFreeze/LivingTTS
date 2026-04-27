import Foundation

protocol TextCleaningService {
    func clean(_ capturedText: CapturedText) -> CleanedText
}
