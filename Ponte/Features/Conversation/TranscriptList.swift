import SwiftUI
import UIKit

struct TranscriptList: View {
    let entries: [TranscriptEntry]
    let showBothLanguages: Bool
    let liveTranscript: String?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if entries.isEmpty && liveTranscript == nil {
                        emptyState
                    } else {
                        ForEach(entries) { entry in
                            TranscriptRow(entry: entry, showBoth: showBothLanguages)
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
            .onChange(of: entries.count) { _, _ in
                scrollToBottom(proxy: proxy)
            }
            .onChange(of: liveTranscript) { _, _ in
                scrollToBottom(proxy: proxy)
            }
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

private struct TranscriptRow: View {
    @Environment(AppState.self) private var app
    let entry: TranscriptEntry
    let showBoth: Bool

    private var isReplaying: Bool { app.replayingEntryID == entry.id }
    private var canReplay: Bool { app.conversationState == .idle || isReplaying }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(entry.direction.displayArrow)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(entry.timestamp, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Button {
                    if isReplaying { app.stopReplay() } else { app.replay(entry) }
                } label: {
                    Image(systemName: isReplaying ? "stop.fill" : "speaker.fill")
                        .font(.caption)
                        .foregroundStyle(isReplaying ? Theme.terracotta : .secondary)
                }
                .disabled(!canReplay)
                .buttonStyle(.plain)
            }

            if showBoth {
                Text(entry.sourceText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            Text(entry.translatedText)
                .font(.body)
                .foregroundStyle(Theme.ink)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Theme.paper)
                .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
        )
        .contextMenu {
            Button {
                UIPasteboard.general.string = "\(entry.sourceText)\n→\n\(entry.translatedText)"
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            Button {
                app.replay(entry)
            } label: {
                Label("Replay", systemImage: "speaker.fill")
            }
        }
    }
}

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
                .background(
                    RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.4))
                )
        )
    }
}
