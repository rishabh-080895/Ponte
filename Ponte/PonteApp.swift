import SwiftUI
import SwiftData
import AVFoundation
import Speech

@main
struct PonteApp: App {
    @State private var rootState: AppState
    @State private var hasPermissions: Bool

    init() {
        let audioSession = AudioSessionManager()
        let stt = STTService()
        let personalityLoader = PersonalitySkillLoader()
        do {
            try personalityLoader.bootstrapIfNeeded()
        } catch {
            // Bootstrapping is best-effort; the personality editor will surface
            // write errors if the Documents directory is unwritable.
        }
        let translator = TranslationService(personalityLoader: personalityLoader)
        let tts = AppleTTSEngine()
        let reachability = ReachabilityMonitor()

        do {
            try audioSession.activate()
        } catch {
            // Activation can fail at launch if the audio hardware isn't ready;
            // subsequent calls to `start()` on the engine will surface errors clearly.
        }

        // Pre-warm: establishes the TCP+TLS connection to api.anthropic.com and
        // primes the prompt cache for both directions, so the first real translation
        // skips connection setup and gets a cache hit on the system prompt.
        translator.warmUp()

        let appState = AppState(
            audioSession: audioSession,
            stt: stt,
            translator: translator,
            tts: tts,
            personalityLoader: personalityLoader,
            reachability: reachability
        )

        _rootState = State(initialValue: appState)

        let mic = AVAudioApplication.shared.recordPermission == .granted
        let speech = SFSpeechRecognizer.authorizationStatus() == .authorized
        _hasPermissions = State(initialValue: mic && speech)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasPermissions {
                    ConversationView()
                        .environment(rootState)
                } else {
                    PermissionsView {
                        hasPermissions = true
                    }
                }
            }
            .preferredColorScheme(.light)
        }
        .modelContainer(for: TranscriptEntry.self)
    }
}
