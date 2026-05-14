import Foundation
import Observation
import SwiftData

enum ConversationState: Equatable {
    case idle
    case listeningItalian
    case listeningEnglish
    case pendingConfirmation   // English spoken; waiting for user to confirm before translating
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

    var isBusy: Bool {
        isListening || isTranslating || isSpeaking
    }
}

@MainActor
@Observable
final class AppState {
    // User-facing state
    var conversationState: ConversationState = .idle
    var direction: ConversationDirection = .meToThem
    var errorMessage: String?
    var replayingEntryID: UUID?
    var pendingTranscript: String = ""

    var autoFlip: Bool = UserDefaults.standard.object(forKey: "autoFlip") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoFlip, forKey: "autoFlip") }
    }
    var showBothLanguages: Bool = UserDefaults.standard.object(forKey: "showBothLanguages") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showBothLanguages, forKey: "showBothLanguages") }
    }

    // AI Suggestions
    var aiSuggestions: [PhraseSuggestion] = []
    var isLoadingAISuggestions: Bool = false
    var playingPhraseID: UUID? = nil
    var itineraryContext: String = UserDefaults.standard.string(forKey: "itineraryContext") ?? "" {
        didSet { UserDefaults.standard.set(itineraryContext, forKey: "itineraryContext") }
    }

    // Services
    let audioSession: AudioSessionManager
    let stt: STTService
    let translator: TranslationService
    let tts: TTSEngine
    let personalityLoader: PersonalitySkillLoader
    let reachability: ReachabilityMonitor
    let aiSuggestionService = AISuggestionService()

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

    /// Start listening in a specific direction (called by the two speaker buttons).
    func startListeningAs(_ dir: ConversationDirection) {
        guard conversationState == .idle else { return }
        guard reachability.isConnected else {
            errorMessage = "No internet — translation needs a network connection."
            return
        }
        direction = dir
        startListening()
    }

    /// Stop the active listening session (tap-to-stop on the active button).
    func stopListening() {
        guard conversationState.isListening else { return }
        stt.stopListening()
    }

    /// User confirmed the editable transcript — proceed to translate and speak.
    func confirmTranslation() {
        let text = pendingTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { conversationState = .idle; return }
        Task { await proceedWithTranslation(text, direction: direction) }
    }

    /// Discard the pending transcript and start listening again immediately.
    func reRecord() {
        pendingTranscript = ""
        conversationState = .idle
        guard reachability.isConnected else { return }
        startListening()
    }

    /// Discard the pending transcript and return to idle.
    func cancelPending() {
        pendingTranscript = ""
        conversationState = .idle
    }

    /// Inject a quick phrase directly into the confirmation screen.
    func useQuickPhrase(_ phrase: String) {
        guard conversationState == .idle else { return }
        guard reachability.isConnected else {
            errorMessage = "No internet — translation needs a network connection."
            return
        }
        direction = .meToThem
        pendingTranscript = phrase
        conversationState = .pendingConfirmation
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
    }

    func cancelCurrentTurn() {
        stt.cancel()
        tts.stop()
        pendingTranscript = ""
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

    var isMicDisabled: Bool {
        !reachability.isConnected && conversationState == .idle
    }

    // MARK: - AI Suggestions

    func fetchAISuggestions(recentTranscript: String = "") async {
        guard !isLoadingAISuggestions else { return }
        guard reachability.isConnected else {
            errorMessage = "No internet — AI suggestions need a network connection."
            return
        }
        isLoadingAISuggestions = true
        defer { isLoadingAISuggestions = false }
        do {
            aiSuggestions = try await aiSuggestionService.suggest(
                recentTranscript: recentTranscript,
                itineraryContext: itineraryContext
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func playPhraseSuggestion(_ suggestion: PhraseSuggestion) {
        if playingPhraseID == suggestion.id {
            tts.stop()
            return
        }
        guard conversationState == .idle else { return }
        Task {
            playingPhraseID = suggestion.id
            await speak(suggestion.fullItalian, direction: .meToThem)
            playingPhraseID = nil
            conversationState = .idle
        }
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

        // Snapshot direction now — autoFlip or a tap cannot change it while we
        // are not idle, but capture it explicitly for clarity and safety.
        let capturedDirection = direction

        if capturedDirection == .meToThem {
            // Pause and show confirmation so the user can review/edit before Italian plays.
            pendingTranscript = trimmed
            conversationState = .pendingConfirmation
            return
        }

        // themToMe: auto-translate Italian → English immediately.
        await proceedWithTranslation(trimmed, direction: capturedDirection)
    }

    private func proceedWithTranslation(_ text: String, direction: ConversationDirection) async {
        conversationState = (direction == .themToMe) ? .translatingToEnglish : .translatingToItalian

        let translated: String
        do {
            translated = try await translator.translate(text, direction: direction)
        } catch {
            errorMessage = error.localizedDescription
            conversationState = .idle
            return
        }

        persist(sourceText: text, translatedText: translated, direction: direction)
        await speak(translated, direction: direction)

        if autoFlip { self.direction.flip() }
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
                do {
                    try audioSession.forceSpeakerOutput()
                    didOverride = true
                } catch {}
            }
            conversationState = .speakingItalian
        } else {
            conversationState = .speakingEnglish
        }

        do {
            try await tts.speak(text, locale: locale)
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }

        if didOverride {
            try? audioSession.restoreDefaultRoute()
        }

        // TTS can deactivate the shared AVAudioSession. Re-activate it so the
        // next STT session can start the AVAudioEngine without failure.
        audioSession.reactivate()
    }
}
