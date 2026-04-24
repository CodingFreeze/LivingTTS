import Foundation

struct VoiceOption: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String
    let subtitle: String?
}
