import Foundation
import Observation
import SwiftData

enum ConversationState: Equatable {
    case idle
    case listeningItalian
    case listeningEnglish
    case translatingToEnglish
    case translatingToItalian
    case speakingEnglish
    case speakingItalian

    var isListening: Bool {
        self == .listeningItalian || self == .listeningEnglish
    }

    var isTranslating: Bool {
        self == .translatingToEnglish || self == .translatingToItalian
    }

    var isSpeaking: Bool {
        self == .speakingEnglish || self == .speakingItalian
    }
}

@MainActor
@Observable
final class AppState {
    // User-facing state
    var conversationState: ConversationState = .idle
    var direction: ConversationDirection = .themToMe
    var errorMessage: String?
    var replayingEntryID: UUID?

    var autoFlip: Bool = UserDefaults.standard.object(forKey: "autoFlip") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoFlip, forKey: "autoFlip") }
    }
    var showBothLanguages: Bool = UserDefaults.standard.object(forKey: "showBothLanguages") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showBothLanguages, forKey: "showBothLanguages") }
    }

    // Services
    let audioSession: AudioSessionManager
    let stt: STTService
    let translator: TranslationService
    let tts: TTSEngine
    let personalityLoader: PersonalitySkillLoader
    let reachability: ReachabilityMonitor

    // Injected after the ModelContainer is built so we can persist transcripts.
    var modelContext: ModelContext?

    init(audioSession: AudioSessionManager,
         stt: STTService,
         translator: TranslationService,
         tts: TTSEngine,
         personalityLoader: PersonalitySkillLoader,
         reachability: ReachabilityMonitor) {
        self.audioSession = audioSession
        self.stt = stt
        self.translator = translator
        self.tts = tts
        self.personalityLoader = personalityLoader
        self.reachability = reachability

        wireSTTCallbacks()
    }

    // MARK: - Public UI actions

    func toggleDirection() {
        guard conversationState == .idle else { return }
        direction.flip()
    }

    func micTapped() {
        switch conversationState {
        case .idle:
            guard reachability.isConnected else {
                errorMessage = "No internet — translation needs a network connection."
                return
            }
            startListening()
        case .listeningItalian, .listeningEnglish:
            stt.stopListening()
        case .translatingToEnglish, .translatingToItalian, .speakingEnglish, .speakingItalian:
            // Busy — ignore extra taps so double-tapping doesn't crash anything.
            break
        }
    }

    func replay(_ entry: TranscriptEntry) {
        guard conversationState == .idle else { return }
        Task {
            replayingEntryID = entry.id
            await speak(entry.translatedText, direction: entry.direction)
            replayingEntryID = nil
            conversationState = .idle
        }
    }

    func stopReplay() {
        guard replayingEntryID != nil else { return }
        tts.stop()
        // speak() catches CancellationError and returns → Task sets replayingEntryID = nil + state = .idle
    }

    func cancelCurrentTurn() {
        stt.cancel()
        tts.stop()
        try? audioSession.restoreDefaultRoute()
        conversationState = .idle
    }

    func clearHistory() {
        guard let ctx = modelContext else { return }
        do {
            let entries = try ctx.fetch(FetchDescriptor<TranscriptEntry>())
            for entry in entries { ctx.delete(entry) }
            try ctx.save()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var statusText: String {
        switch conversationState {
        case .idle:
            if !reachability.isConnected {
                return "No connection — translation needs internet"
            }
            return "Tap to speak \(direction.sourceLanguageName)"
        case .listeningItalian: return "Listening in Italian…"
        case .listeningEnglish: return "Listening in English…"
        case .translatingToEnglish: return "Translating to English…"
        case .translatingToItalian: return "Translating to Italian…"
        case .speakingEnglish: return "Playing English 🎧"
        case .speakingItalian: return "Playing Italian 🔊"
        }
    }

    var isMicDisabled: Bool {
        !reachability.isConnected && conversationState == .idle
    }

    // MARK: - Private orchestration

    private func wireSTTCallbacks() {
        stt.onFinalized = { [weak self] text in
            Task { @MainActor in
                guard let self else { return }
                await self.handleFinalTranscript(text)
            }
        }
        stt.onError = { [weak self] err in
            Task { @MainActor in
                guard let self else { return }
                self.errorMessage = err.localizedDescription
                self.conversationState = .idle
            }
        }
    }

    private func startListening() {
        do {
            try stt.startListening(locale: direction.sourceLocale)
            conversationState = (direction == .themToMe) ? .listeningItalian : .listeningEnglish
        } catch let err as STTError {
            errorMessage = err.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleFinalTranscript(_ raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            conversationState = .idle
            return
        }

        conversationState = (direction == .themToMe) ? .translatingToEnglish : .translatingToItalian

        let translated: String
        do {
            translated = try await translator.translate(trimmed, direction: direction)
        } catch {
            errorMessage = error.localizedDescription
            conversationState = .idle
            return
        }

        persist(sourceText: trimmed, translatedText: translated, direction: direction)

        await speak(translated, direction: direction)

        if autoFlip { direction.flip() }
        conversationState = .idle
    }

    private func persist(sourceText: String, translatedText: String, direction: ConversationDirection) {
        guard let ctx = modelContext else { return }
        let entry = TranscriptEntry(direction: direction,
                                    sourceText: sourceText,
                                    translatedText: translatedText)
        ctx.insert(entry)
        try? ctx.save()
    }

    private func speak(_ text: String, direction: ConversationDirection) async {
        let locale = direction.targetLocale
        var didOverride = false

        if direction == .meToThem {
            if !audioSession.privateMode {
                // Partner needs to hear this — force output to the phone's loudspeaker.
                do {
                    try audioSession.forceSpeakerOutput()
                    didOverride = true
                } catch {
                    // Non-fatal; fall back to default route.
                }
            }
            conversationState = .speakingItalian
        } else {
            conversationState = .speakingEnglish
        }

        do {
            try await tts.speak(text, locale: locale)
        } catch is CancellationError {
            // user cancelled — fine
        } catch {
            errorMessage = error.localizedDescription
        }

        if didOverride {
            try? audioSession.restoreDefaultRoute()
        }
    }
}
