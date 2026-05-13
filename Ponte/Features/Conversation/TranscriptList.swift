import SwiftUI
import UIKit

struct TranscriptList: View {
    let entries: [TranscriptEntry]
    let showBothLanguages: Bool
    let liveTranscript: String?

    @State private var selectedEntry: TranscriptEntry?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if entries.isEmpty && liveTranscript == nil {
                        emptyState
                    } else {
                        ForEach(entries) { entry in
                            TranscriptRow(entry: entry, showBoth: showBothLanguages) {
                                selectedEntry = entry
                            }
                            .id(entry.id)
                        }
                    }
                    if let live = liveTranscript, !live.isEmpty {
                        LiveTranscriptRow(text: live).id("live")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .onChange(of: entries.count) { _, _ in scrollToBottom(proxy: proxy) }
            .onChange(of: liveTranscript) { _, _ in scrollToBottom(proxy: proxy) }
        }
        .sheet(item: $selectedEntry) { entry in
            EntryReplaySheet(entry: entry, showBoth: showBothLanguages)
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.25)) {
            if liveTranscript != nil {
                proxy.scrollTo("live", anchor: .bottom)
            } else if let last = entries.last {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "quote.bubble")
                .font(.system(size: 44))
                .foregroundStyle(.secondary.opacity(0.6))
            Text("Tap the microphone to start translating.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

// MARK: - Transcript Row

private struct TranscriptRow: View {
    let entry: TranscriptEntry
    let showBoth: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                // Header: direction arrow + time together on the left
                HStack(spacing: 6) {
                    Text(entry.direction.displayArrow)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(entry.timestamp, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary.opacity(0.6))
                }

                if showBoth {
                    Text(entry.sourceText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }

                Text(entry.translatedText)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Theme.paper)
                    .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                UIPasteboard.general.string = "\(entry.sourceText)\n→\n\(entry.translatedText)"
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
        }
    }
}

// MARK: - Entry Replay Sheet

private struct EntryReplaySheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let entry: TranscriptEntry
    let showBoth: Bool

    private var isReplaying: Bool { app.replayingEntryID == entry.id }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()
                VStack(spacing: 24) {
                    Spacer()

                    // Direction badge
                    Text(entry.direction.displayArrow)
                        .font(.title2)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.9))
                            .shadow(color: .black.opacity(0.06), radius: 3, y: 1))

                    // Translation card
                    VStack(alignment: .leading, spacing: 10) {
                        if showBoth {
                            Text(entry.sourceText)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        Text(entry.translatedText)
                            .font(.title3.weight(.medium))
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
                    )
                    .padding(.horizontal, 24)

                    // Play / Stop button
                    Button {
                        if isReplaying {
                            app.stopReplay()
                        } else {
                            app.replay(entry)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: isReplaying ? "stop.fill" : "play.fill")
                                .font(.title3.weight(.semibold))
                            Text(isReplaying ? "Stop" : "Play")
                                .font(.headline)
                        }
                        .foregroundStyle(.white)
                        .frame(width: 160)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill(isReplaying ? Color(red: 0.72, green: 0.22, blue: 0.18) : Theme.terracotta)
                                .shadow(color: Theme.terracotta.opacity(0.35), radius: 6, y: 3)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!app.conversationState.isSpeaking && app.conversationState != .idle && !isReplaying)
                    .animation(.easeInOut(duration: 0.15), value: isReplaying)

                    Spacer()

                    Text(entry.timestamp, style: .date)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 8)
                }
            }
            .navigationTitle("Replay")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        if isReplaying { app.stopReplay() }
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Live Transcript Row

private struct LiveTranscriptRow: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle().fill(Color.red.opacity(0.6)).frame(width: 6, height: 6)
                Text("Listening…").font(.caption2).foregroundStyle(.secondary)
                Spacer()
            }
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Theme.terracotta.opacity(0.3), lineWidth: 1)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.4)))
        )
    }
}
