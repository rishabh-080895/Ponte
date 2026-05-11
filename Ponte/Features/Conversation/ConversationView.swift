import SwiftUI
import SwiftData

struct ConversationView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TranscriptEntry.timestamp, order: .forward) private var entries: [TranscriptEntry]
    @State private var showSettings = false

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()
                VStack(spacing: 0) {
                    TranscriptList(
                        entries: entries,
                        showBothLanguages: app.showBothLanguages,
                        liveTranscript: liveTranscriptText
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    micPanel
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("Ponte")
                        .font(.system(.title3, design: .serif).weight(.semibold))
                        .foregroundStyle(Theme.ink)
                }
                ToolbarItem(placement: .principal) {
                    DirectionToggle(direction: app.direction, disabled: app.conversationState != .idle) {
                        app.toggleDirection()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill").foregroundStyle(Theme.ink)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environment(app)
            }
            .alert("Something went wrong",
                   isPresented: Binding(get: { app.errorMessage != nil },
                                        set: { if !$0 { app.errorMessage = nil } })) {
                Button("OK", role: .cancel) { app.errorMessage = nil }
            } message: {
                Text(app.errorMessage ?? "")
            }
            .onAppear {
                if app.modelContext == nil {
                    app.modelContext = modelContext
                }
            }
        }
    }

    private var liveTranscriptText: String? {
        app.conversationState.isListening ? app.stt.liveTranscript : nil
    }

    private var micPanel: some View {
        VStack(spacing: 10) {
            Text(app.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 8)

            BigMicButton(state: app.conversationState, disabled: app.isMicDisabled) {
                app.micTapped()
            }
            .padding(.vertical, 4)

            HStack {
                if !app.reachability.isConnected {
                    Label("Offline", systemImage: "wifi.slash")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
                Spacer()
                if app.audioSession.isEarpodsConnected {
                    Button {
                        app.audioSession.privateMode.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: app.audioSession.privateMode ? "earbuds" : "earbuds.case")
                                .font(.caption2)
                            Text(app.audioSession.privateMode ? "Private" : "Shared")
                                .font(.caption2)
                        }
                        .foregroundStyle(app.audioSession.privateMode ? Theme.terracotta : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(app.audioSession.privateMode
                                      ? Theme.terracotta.opacity(0.12)
                                      : Color.secondary.opacity(0.08))
                        )
                    }
                    .buttonStyle(.plain)
                }
                Text("\(app.audioSession.currentRouteIcon) \(app.audioSession.currentRouteDescription)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 28)
        .background(
            LinearGradient(
                colors: [Theme.canvas.opacity(0), Theme.canvas],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

enum Theme {
    // Warm, calm, trustworthy visual identity.
    static let canvas = Color(red: 0.980, green: 0.969, blue: 0.949)     // #FAF7F2
    static let terracotta = Color(red: 0.722, green: 0.361, blue: 0.220) // #B85C38
    static let ink = Color(red: 0.106, green: 0.090, blue: 0.075)
    static let paper = Color.white.opacity(0.72)
}
