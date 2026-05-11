import SwiftUI
import AVFoundation

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @State private var showClearConfirm = false

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            Form {
                Section("Personality") {
                    NavigationLink {
                        PersonalityEditorView()
                            .environment(app)
                    } label: {
                        Label("Edit personality profile", systemImage: "person.text.rectangle")
                    }
                    Text("Applied to English → Italian translations. Italian → English does not use the profile.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Section("Behavior") {
                    Toggle("Auto-flip direction after each turn", isOn: $app.autoFlip)
                    Toggle("Show transcript in both languages", isOn: $app.showBothLanguages)
                }

                Section("Voices on this device") {
                    VoiceListView(title: "Italian", languagePrefix: "it")
                    VoiceListView(title: "English", languagePrefix: "en")
                    Text("Download enhanced voices in iPhone Settings → Accessibility → Spoken Content → Voices.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Section("Data") {
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("Clear transcript history", systemImage: "trash")
                    }
                }

                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.versionString).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Model")
                        Spacer()
                        Text("Claude Haiku 4.5").foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Clear all transcript history?",
                                isPresented: $showClearConfirm,
                                titleVisibility: .visible) {
                Button("Clear history", role: .destructive) { app.clearHistory() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

private struct VoiceListView: View {
    let title: String
    let languagePrefix: String

    var body: some View {
        let voices = AppleTTSEngine.availableVoices(forLanguagePrefix: languagePrefix)
        DisclosureGroup(title) {
            if voices.isEmpty {
                Text("No \(title) voices installed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(voices, id: \.identifier) { voice in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(voice.name)
                            Text(voice.language)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(qualityLabel(voice.quality))
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(qualityColor(voice.quality).opacity(0.2))
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    private func qualityLabel(_ q: AVSpeechSynthesisVoiceQuality) -> String {
        switch q {
        case .premium: return "Premium"
        case .enhanced: return "Enhanced"
        default: return "Default"
        }
    }

    private func qualityColor(_ q: AVSpeechSynthesisVoiceQuality) -> Color {
        switch q {
        case .premium: return .green
        case .enhanced: return .blue
        default: return .gray
        }
    }
}

extension Bundle {
    var versionString: String {
        let v = (infoDictionary?["CFBundleShortVersionString"] as? String) ?? "?"
        let b = (infoDictionary?["CFBundleVersion"] as? String) ?? "?"
        return "\(v) (\(b))"
    }
}
