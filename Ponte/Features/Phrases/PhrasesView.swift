import SwiftUI
import SwiftData

struct PhrasesView: View {
    @Environment(AppState.self) private var app
    @Query(sort: \TranscriptEntry.timestamp, order: .forward) private var entries: [TranscriptEntry]
    @State private var showItinerarySheet = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                aiSuggestionPanel
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
            }
        }
        .sheet(isPresented: $showItinerarySheet) {
            itinerarySheet
        }
    }

    // MARK: - AI Suggestion Panel

    private var aiSuggestionPanel: some View {
        VStack(spacing: 0) {

            // Header
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.caption.weight(.bold))
                Text("SUGGESTED FOR YOUR NEXT STOP")
                    .font(.caption.weight(.semibold))
                    .tracking(0.5)
                Spacer()
            }
            .foregroundStyle(Theme.aiPurple)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)

            // Context strip
            if !app.itineraryContext.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "location.fill")
                        .font(.caption2.weight(.semibold))
                    Text(app.itineraryContext)
                        .font(.caption)
                        .lineLimit(1)
                    Spacer()
                }
                .foregroundStyle(Theme.aiPurple.opacity(0.85))
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }

            Divider().padding(.horizontal, 16)

            // Suggestion list or states
            if app.isLoadingAISuggestions {
                HStack(spacing: 10) {
                    ProgressView().tint(Theme.aiPurple)
                    Text("Generating suggestions…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else if app.aiSuggestions.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(app.aiSuggestions.enumerated()), id: \.element.id) { idx, s in
                        suggestionRow(s)
                        if idx < app.aiSuggestions.count - 1 {
                            Divider().padding(.leading, 60)
                        }
                    }
                }
            }

            Divider()

            // Bottom buttons
            HStack(spacing: 0) {
                Button {
                    let transcript = entries.suffix(5)
                        .map { "\($0.sourceText) → \($0.translatedText)" }
                        .joined(separator: "\n")
                    Task { await app.fetchAISuggestions(recentTranscript: transcript) }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.2.circlepath")
                            .font(.caption.weight(.semibold))
                        Text("Get more ideas")
                            .font(.subheadline)
                    }
                    .foregroundStyle(app.isLoadingAISuggestions ? Theme.aiPurple.opacity(0.4) : Theme.aiPurple)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                }
                .buttonStyle(.plain)
                .disabled(app.isLoadingAISuggestions)

                Rectangle()
                    .fill(Color.black.opacity(0.08))
                    .frame(width: 1, height: 20)

                Button {
                    showItinerarySheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.caption.weight(.semibold))
                        Text("Itinerary")
                            .font(.subheadline)
                    }
                    .foregroundStyle(Theme.aiPurple)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Theme.aiPanelBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Theme.aiPanelBorder, lineWidth: 1)
                )
        )
    }

    // MARK: - Suggestion row

    private func suggestionRow(_ s: PhraseSuggestion) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.aiPurple.opacity(0.12))
                    .frame(width: 36, height: 36)
                Image(systemName: s.icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.aiPurple)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(s.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Text("\"\(s.italianPreview)\"")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                app.playPhraseSuggestion(s)
            } label: {
                ZStack {
                    Circle()
                        .fill(app.playingPhraseID == s.id ? Color(red: 0.55, green: 0.20, blue: 0.55) : Theme.aiPurple)
                        .frame(width: 34, height: 34)
                    Image(systemName: app.playingPhraseID == s.id ? "stop.fill" : "play.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .buttonStyle(.plain)
            .disabled(app.conversationState != .idle && app.playingPhraseID != s.id)
            .opacity((app.conversationState != .idle && app.playingPhraseID != s.id) ? 0.4 : 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 30))
                .foregroundStyle(Theme.aiPurple.opacity(0.35))
            Text("Tap 'Get more ideas' to generate\ncontextual phrases for your next stop.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    // MARK: - Itinerary sheet

    private var itinerarySheet: some View {
        @Bindable var app = app
        return NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 16) {
                    Text("Describe your next stop — the AI uses this to suggest relevant phrases.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    TextField("e.g. Tonight 7:30 PM · Trattoria Da Mario · Florence",
                              text: $app.itineraryContext,
                              axis: .vertical)
                        .font(.body)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white)
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.black.opacity(0.1), lineWidth: 1))
                        )
                        .lineLimit(3)

                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle("Itinerary Context")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showItinerarySheet = false }
                }
            }
        }
    }
}
