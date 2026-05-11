import Foundation
import SwiftData

// v1 reads the personality from files on disk via PersonalitySkillLoader.
// This SwiftData model is a cache for v2 — it lets us version edits without
// rewriting the user's SKILL.md until they explicitly save.
@Model
final class PersonalityProfile {
    var lastLoaded: Date
    var skillBody: String
    var vocabulary: String
    var avoid: String
    var examples: String

    init(skillBody: String = "",
         vocabulary: String = "",
         avoid: String = "",
         examples: String = "",
         lastLoaded: Date = Date()) {
        self.skillBody = skillBody
        self.vocabulary = vocabulary
        self.avoid = avoid
        self.examples = examples
        self.lastLoaded = lastLoaded
    }
}
