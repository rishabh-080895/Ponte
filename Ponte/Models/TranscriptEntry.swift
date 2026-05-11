import Foundation
import SwiftData

@Model
final class TranscriptEntry {
    @Attribute(.unique) var id: UUID
    var timestamp: Date
    var directionRaw: String
    var sourceText: String
    var translatedText: String

    var direction: ConversationDirection {
        get { ConversationDirection(rawValue: directionRaw) ?? .themToMe }
        set { directionRaw = newValue.rawValue }
    }

    init(direction: ConversationDirection,
         sourceText: String,
         translatedText: String,
         timestamp: Date = Date()) {
        self.id = UUID()
        self.directionRaw = direction.rawValue
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.timestamp = timestamp
    }
}
