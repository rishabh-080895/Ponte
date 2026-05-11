import SwiftUI

struct PersonalityEditorView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var skillText: String = ""
    @State private var vocabText: String = ""
    @State private var avoidText: String = ""
    @State private var activeTab: Tab = .skill
    @State private var saveError: String?
    @State private var didLoad = false

    enum Tab: String, CaseIterable, Identifiable {
        case skill = "SKILL.md"
        case vocab = "vocabulary.md"
        case avoid = "avoid.md"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $activeTab) {
                ForEach(Tab.allCases) { t in Text(t.rawValue).tag(t) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 10)

            TextEditor(text: currentBinding())
                .font(.system(.body, design: .monospaced))
                .scrollContentBackground(.hidden)
                .background(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.vertical, 12)

            footer
        }
        .background(Theme.canvas.ignoresSafeArea())
        .navigationTitle("Personality")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") { save() }
                    .disabled(!hasChanges)
                    .bold()
            }
        }
        .onAppear(perform: load)
        .alert("Save failed",
               isPresented: Binding(get: { saveError != nil },
                                    set: { if !$0 { saveError = nil } })) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("File: \(fileURLDescription)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("Changes take effect on the next English → Italian translation.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.bottom, 12)
    }

    private var fileURLDescription: String {
        let loader = app.personalityLoader
        switch activeTab {
        case .skill: return loader.skillURL.lastPathComponent
        case .vocab: return loader.vocabURL.lastPathComponent
        case .avoid: return loader.avoidURL.lastPathComponent
        }
    }

    private func currentBinding() -> Binding<String> {
        switch activeTab {
        case .skill: return $skillText
        case .vocab: return $vocabText
        case .avoid: return $avoidText
        }
    }

    private var hasChanges: Bool {
        let p = app.personalityLoader.currentProfile
        return skillText != p.skillBody
            || vocabText != p.vocabulary
            || avoidText != p.avoid
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        let p = app.personalityLoader.currentProfile
        skillText = p.skillBody
        vocabText = p.vocabulary
        avoidText = p.avoid
    }

    private func save() {
        do {
            try app.personalityLoader.writeSkill(skillText)
            try app.personalityLoader.writeVocabulary(vocabText)
            try app.personalityLoader.writeAvoid(avoidText)
        } catch {
            saveError = error.localizedDescription
        }
    }
}
