import Foundation
import Observation

struct LoadedPersonality {
    var skillBody: String
    var vocabulary: String
    var avoid: String
    var examples: String

    static let empty = LoadedPersonality(skillBody: "", vocabulary: "", avoid: "", examples: "")
}

@Observable
final class PersonalitySkillLoader {
    var currentProfile: LoadedPersonality = .empty

    private let fm = FileManager.default

    var personalityFolderURL: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("personality", isDirectory: true)
    }

    var skillURL: URL { personalityFolderURL.appendingPathComponent("SKILL.md") }
    var vocabURL: URL { personalityFolderURL.appendingPathComponent("vocabulary.md") }
    var avoidURL: URL { personalityFolderURL.appendingPathComponent("avoid.md") }
    var examplesDirURL: URL { personalityFolderURL.appendingPathComponent("examples", isDirectory: true) }

    func bootstrapIfNeeded() throws {
        let folder = personalityFolderURL
        if !fm.fileExists(atPath: folder.path) {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try copyBundledDefaults(into: folder)
        }
        try reload()
    }

    func reload() throws {
        let skill = (try? String(contentsOf: skillURL, encoding: .utf8)) ?? ""
        let vocab = (try? String(contentsOf: vocabURL, encoding: .utf8)) ?? ""
        let avoid = (try? String(contentsOf: avoidURL, encoding: .utf8)) ?? ""

        var examplesText = ""
        if fm.fileExists(atPath: examplesDirURL.path) {
            let contents = (try? fm.contentsOfDirectory(at: examplesDirURL, includingPropertiesForKeys: nil)) ?? []
            let mdFiles = contents
                .filter { $0.pathExtension.lowercased() == "md" }
                .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
            for url in mdFiles {
                if let txt = try? String(contentsOf: url, encoding: .utf8) {
                    examplesText += "\n\n=== \(url.lastPathComponent) ===\n\(txt)"
                }
            }
        }

        currentProfile = LoadedPersonality(
            skillBody: skill,
            vocabulary: vocab,
            avoid: avoid,
            examples: examplesText
        )
    }

    func writeSkill(_ text: String) throws {
        try ensureFolder()
        try text.data(using: .utf8)?.write(to: skillURL, options: .atomic)
        try reload()
    }

    func writeVocabulary(_ text: String) throws {
        try ensureFolder()
        try text.data(using: .utf8)?.write(to: vocabURL, options: .atomic)
        try reload()
    }

    func writeAvoid(_ text: String) throws {
        try ensureFolder()
        try text.data(using: .utf8)?.write(to: avoidURL, options: .atomic)
        try reload()
    }

    private func ensureFolder() throws {
        if !fm.fileExists(atPath: personalityFolderURL.path) {
            try fm.createDirectory(at: personalityFolderURL, withIntermediateDirectories: true)
        }
    }

    private func copyBundledDefaults(into folder: URL) throws {
        let pairs: [(resource: String, ext: String, filename: String)] = [
            ("SKILL", "md", "SKILL.md"),
            ("vocabulary", "md", "vocabulary.md"),
            ("avoid", "md", "avoid.md")
        ]
        for (res, ext, filename) in pairs {
            let destURL = folder.appendingPathComponent(filename)
            guard !fm.fileExists(atPath: destURL.path) else { continue }
            // Folder reference in the app bundle preserves the `DefaultPersonality` subdirectory.
            if let src = Bundle.main.url(forResource: res, withExtension: ext, subdirectory: "DefaultPersonality") {
                try? fm.copyItem(at: src, to: destURL)
            } else if let src = Bundle.main.url(forResource: res, withExtension: ext) {
                try? fm.copyItem(at: src, to: destURL)
            }
        }
    }
}
