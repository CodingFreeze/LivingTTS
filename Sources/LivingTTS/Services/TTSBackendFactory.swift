import Foundation

@MainActor
enum TTSBackendFactory {
    static func makeBackend(for backend: AppPreferences.Backend) -> TTSBackend {
        switch backend {
        case .system:
            SystemTTSBackend()
        case .voxtralLocal:
            VoxtralLocalTTSBackend()
        case .qwenLocal:
            QwenLocalTTSBackend()
        }
    }
}
