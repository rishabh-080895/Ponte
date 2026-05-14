import SwiftUI
import SwiftData

private enum AppTab { case translate, phrases }

struct ConversationView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TranscriptEntry.timestamp, order: .forward) private var entries: [TranscriptEntry]
    @State private var showSettings = false
    @State private var selectedTab: AppTab = .translate

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()
                VStack(spacing: 0) {
                    // Custom top bar
                    HStack {
                        Spacer()
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(Theme.ink)
                            .contentShape(Rectangle())
                            .onTapGesture { showSettings = true }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 2)

                    // Tab pill — Translate | Phrases
                    tabPill
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)

                    // Direction pill — always visible
                    directionRow
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)

                    if selectedTab == .translate {
                        // Status label
                        Text(headerText)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .tracking(1)
                            .padding(.bottom, 6)
                            .animation(.easeInOut(duration: 0.2), value: headerText)

                        // Main content — transcript list OR confirmation screen
                        if app.conversationState == .pendingConfirmation {
                            ConfirmationView()
                                .environment(app)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        } else {
                            TranscriptList(
                                entries: entries,
                                showBothLanguages: app.showBothLanguages,
                                liveTranscript: app.conversationState.isListening ? app.stt.liveTranscript : nil
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.opacity)
                        }

                        // Bottom panel — only when not in confirmation
                        if app.conversationState != .pendingConfirmation {
                            bottomPanel
                        }
                    } else {
                        PhrasesView()
                            .environment(app)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.opacity)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.25), value: app.conversationState == .pendingConfirmation)
            .animation(.easeInOut(duration: 0.2), value: selectedTab)
            .navigationBarHidden(true)
            .sheet(isPresented: $showSettings) {
                SettingsView().environment(app)
            }
            .alert("Something went wrong",
                   isPresented: Binding(get: { app.errorMessage != nil },
                                        set: { if !$0 { app.errorMessage = nil } })) {
                Button("OK", role: .cancel) { app.errorMessage = nil }
            } message: {
                Text(app.errorMessage ?? "")
            }
            .onAppear {
                if app.modelContext == nil { app.modelContext = modelContext }
            }
        }
    }

    // MARK: - Tab pill

    private var tabPill: some View {
        HStack(spacing: 2) {
            tabButton(icon: "mic.fill", label: "Translate", tab: .translate)
            tabButton(icon: "text.bubble", label: "Phrases", tab: .phrases)
        }
        .padding(3)
        .background(Capsule().fill(Color.black.opacity(0.07)))
    }

    private func tabButton(icon: String, label: String, tab: AppTab) -> some View {
        Button { selectedTab = tab } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                Text(label)
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(selectedTab == tab ? Theme.ink : Color.secondary)
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(selectedTab == tab ? Color.white : Color.clear)
                    .shadow(color: selectedTab == tab ? Color.black.opacity(0.08) : Color.clear, radius: 3, y: 1)
            )
            .animation(.easeInOut(duration: 0.18), value: selectedTab)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Header

    private var headerText: String {
        switch app.conversationState {
        case .pendingConfirmation:              return "AFTER YOU FINISH SPEAKING"
        case .listeningItalian,
             .listeningEnglish:                return "LISTENING…"
        case .translatingToEnglish,
             .translatingToItalian:            return "TRANSLATING…"
        case .speakingEnglish,
             .speakingItalian:                 return "SPEAKING…"
        case .idle:
            return app.reachability.isConnected ? "READY TO TRANSLATE" : "NO CONNECTION"
        }
    }

    // MARK: - Direction row

    private var directionRow: some View {
        ZStack {
            // Centre: direction pill + swap — always centred
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(app.direction == .meToThem ? "🇺🇸 English" : "🇮🇹 Italiano")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.pillText.opacity(0.6))
                    Text(app.direction == .meToThem ? "🇮🇹 Italiano" : "🇺🇸 English")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(Theme.pillText)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Capsule().fill(Theme.pillBg)
                    .shadow(color: Theme.pillText.opacity(0.08), radius: 4, y: 1))
                .animation(.easeInOut(duration: 0.2), value: app.direction)

                Button {
                    app.toggleDirection()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "repeat")
                            .font(.caption.weight(.semibold))
                        Text("Swap")
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(Theme.ink.opacity(0.75))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(Color.white)
                            .overlay(Capsule().stroke(Color.black.opacity(0.12), lineWidth: 1))
                            .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(app.conversationState != .idle)
                .opacity(app.conversationState != .idle ? 0.4 : 1)
            }

            // Trailing: earpods toggle
            if app.audioSession.isEarpodsConnected {
                HStack {
                    Spacer()
                    Button {
                        app.audioSession.privateMode.toggle()
                    } label: {
                        Image(systemName: app.audioSession.privateMode ? "earbuds" : "earbuds.case")
                            .font(.subheadline)
                            .foregroundStyle(app.audioSession.privateMode ? Theme.terracotta : .secondary)
                            .padding(8)
                            .background(Circle().fill(Color.white.opacity(0.9))
                                .shadow(color: .black.opacity(0.06), radius: 3, y: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Bottom panel

    private var bottomPanel: some View {
        let translatingOrSpeaking = app.conversationState.isTranslating || app.conversationState.isSpeaking
        return VStack(spacing: 0) {
            // AI suggestion bar
            aiSuggestionBar
                .padding(.horizontal, 20)
                .padding(.bottom, 10)

            // Quick phrases
            quickPhrasesRow
                .padding(.bottom, 14)

            // Two speaker buttons
            VStack(spacing: 10) {
                SpeakerButton(
                    label: "I speak English",
                    flag: "🇺🇸",
                    iconName: "mic.fill",
                    subtitle: subtitle(for: .meToThem),
                    isPrimary: app.direction == .meToThem,
                    isActive: app.conversationState.isListening && app.direction == .meToThem,
                    isProcessing: translatingOrSpeaking && app.direction == .meToThem,
                    isDisabled: (app.conversationState.isListening && app.direction == .themToMe) || (translatingOrSpeaking && app.direction == .themToMe)
                ) {
                    handleTap(.meToThem)
                }

                SpeakerButton(
                    label: "They speak Italian",
                    flag: "🇮🇹",
                    iconName: "ear",
                    subtitle: subtitle(for: .themToMe),
                    isPrimary: app.direction == .themToMe,
                    isActive: app.conversationState.isListening && app.direction == .themToMe,
                    isProcessing: translatingOrSpeaking && app.direction == .themToMe,
                    isDisabled: (app.conversationState.isListening && app.direction == .meToThem) || (translatingOrSpeaking && app.direction == .meToThem)
                ) {
                    handleTap(.themToMe)
                }
            }
            .padding(.horizontal, 20)

            // Route + offline indicators
            HStack {
                if !app.reachability.isConnected {
                    Label("Offline", systemImage: "wifi.slash")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
                Spacer()
                Text("\(app.audioSession.currentRouteIcon) \(app.audioSession.currentRouteDescription)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
        }
        .padding(.bottom, 28)
        .padding(.top, 6)
        .background(
            LinearGradient(colors: [Theme.canvas.opacity(0), Theme.canvas],
                           startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func subtitle(for dir: ConversationDirection) -> String {
        if app.conversationState.isListening && app.direction == dir { return "Tap to stop" }
        if app.conversationState.isTranslating || app.conversationState.isSpeaking { return "…" }
        return dir == .meToThem ? "Tap, then speak" : "I'll see English"
    }

    private func handleTap(_ dir: ConversationDirection) {
        if app.conversationState.isListening && app.direction == dir {
            app.stopListening()
        } else {
            app.startListeningAs(dir)
        }
    }

    // MARK: - AI suggestion bar

    private var aiSuggestionBar: some View {
        Button {
            let transcript = entries.suffix(5)
                .map { "\($0.sourceText) → \($0.translatedText)" }
                .joined(separator: "\n")
            Task { await app.fetchAISuggestions(recentTranscript: transcript) }
            selectedTab = .phrases
        } label: {
            HStack {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                Text("Ask AI for what to say next")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.aiPurple.opacity(0.5))
            }
            .foregroundStyle(Theme.aiPurple)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Theme.aiPanelBg)
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.aiPanelBorder, lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Quick phrases

    private var quickPhrasesRow: some View {
        let phrases = ["Hello", "Thank you", "Where is…", "Check, please", "How much?"]
        let isIdle = app.conversationState == .idle
        return VStack(alignment: .leading, spacing: 8) {
            Text("QUICK PHRASES")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.8)
                .padding(.horizontal, 20)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(phrases, id: \.self) { phrase in
                        Button {
                            app.useQuickPhrase(phrase)
                        } label: {
                            Text(phrase)
                                .font(.subheadline)
                                .foregroundStyle(Theme.ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(Color.white)
                                        .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!isIdle)
                        .opacity(isIdle ? 1 : 0.4)
                    }

}
                .padding(.horizontal, 20)
            }
        }
    }
}

// MARK: - Speaker Button

private struct SpeakerButton: View {
    let label: String
    let flag: String
    let iconName: String
    let subtitle: String
    let isPrimary: Bool
    let isActive: Bool
    let isProcessing: Bool  // translating/speaking for this button's direction
    let isDisabled: Bool    // other direction is busy — dim and block taps
    let action: () -> Void

    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(iconCircleColor)
                        .frame(width: 46, height: 46)
                        .scaleEffect(pulse ? 1.08 : 1.0)
                        .animation(
                            pulse
                                ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true)
                                : .default,
                            value: pulse
                        )

                    Group {
                        if isActive {
                            Image(systemName: "waveform")
                                .font(.title3.weight(.semibold))
                        } else if isProcessing {
                            ProgressView().tint(isPrimary ? .white : Theme.terracotta).scaleEffect(0.8)
                        } else {
                            Image(systemName: iconName)
                                .font(.title3.weight(.semibold))
                        }
                    }
                    .foregroundStyle(isPrimary ? .white : Theme.terracotta)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(label)
                            .font(.headline)
                            .foregroundStyle(isPrimary ? .white : Theme.ink)
                        Text(flag)
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(isPrimary ? .white.opacity(0.75) : .secondary)
                        .animation(.easeInOut(duration: 0.15), value: subtitle)
                }

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: isPrimary ? 18 : 16)
                    .fill(buttonBackground)
                    .shadow(color: .black.opacity(isPrimary ? 0.12 : 0.04), radius: isPrimary ? 6 : 3, y: 2)
                    .animation(.easeInOut(duration: 0.3), value: isPrimary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: isPrimary ? 18 : 16)
                    .stroke(isPrimary ? Color.clear : Color(white: 0, opacity: 0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isProcessing)
        .opacity(isDisabled ? 0.45 : 1)
        .animation(.easeInOut(duration: 0.3), value: isPrimary)
        .onChange(of: isActive) { _, active in pulse = active }
    }

    private var buttonBackground: Color {
        if isPrimary {
            return isActive
                ? Color(red: 0.64, green: 0.30, blue: 0.18)   // darker when listening
                : Theme.terracotta
        }
        return .white
    }

    private var iconCircleColor: Color {
        isPrimary
            ? Color.white.opacity(0.22)
            : Theme.terracotta.opacity(0.12)
    }
}

// MARK: - Confirmation View

private struct ConfirmationView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 14) {

                // Capture card — coral tint, editable
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("YOU SAID")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.captureBorder)
                            .tracking(0.6)
                        Spacer()
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundStyle(Theme.captureBorder.opacity(0.7))
                    }

                    TextEditor(text: $app.pendingTranscript)
                        .font(.body)
                        .foregroundStyle(Theme.ink)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 68)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Theme.captureCard)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Theme.captureBorder, lineWidth: 1)
                        )
                )

                // Primary action — green
                let isEmpty = app.pendingTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button {
                    app.confirmTranslation()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform")
                            .font(.subheadline.weight(.semibold))
                        Text("Translate & speak Italian")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(isEmpty ? Theme.confirmGreen.opacity(0.45) : Theme.confirmGreen)
                            .shadow(color: Theme.confirmGreen.opacity(isEmpty ? 0 : 0.30),
                                    radius: 6, y: 3)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isEmpty)

                // Secondary actions
                HStack(spacing: 10) {
                    Button { app.reRecord() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "mic.fill")
                                .font(.caption.weight(.semibold))
                            Text("Re-record")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white)
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.black.opacity(0.08), lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)

                    Button { app.cancelPending() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                            Text("Cancel")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white)
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.black.opacity(0.08), lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                }

                // Auto-flip hint
                HStack(spacing: 4) {
                    Image(systemName: "arrow.2.squarepath")
                        .font(.caption2)
                    Text("After speaking, direction auto-flips to listen for the reply.")
                        .font(.caption2)
                }
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }
}

// MARK: - Theme

enum Theme {
    static let canvas      = Color(red: 0.980, green: 0.969, blue: 0.949)
    static let terracotta  = Color(red: 0.847, green: 0.353, blue: 0.188)   // #D85A30 coral
    static let ink         = Color(red: 0.106, green: 0.090, blue: 0.075)
    static let paper       = Color.white.opacity(0.72)
    static let pillBg      = Color(red: 0.902, green: 0.945, blue: 0.984)   // #E6F1FB
    static let pillText    = Color(red: 0.047, green: 0.267, blue: 0.486)   // #0C447C
    static let captureCard   = Color(red: 0.980, green: 0.925, blue: 0.906)   // #FAECE7
    static let captureBorder = Color(red: 0.941, green: 0.600, blue: 0.482)  // #F0997B
    static let confirmGreen  = Color(red: 0.114, green: 0.620, blue: 0.459)  // #1D9E75
    static let aiPanelBg     = Color(red: 0.933, green: 0.929, blue: 0.996)  // #EEEDFE
    static let aiPanelBorder = Color(red: 0.686, green: 0.663, blue: 0.925)  // #AFA9EC
    static let aiPurple      = Color(red: 0.376, green: 0.337, blue: 0.784)  // #6056C8
}
