import Foundation

enum ConversationDirection: String, Codable, Hashable, CaseIterable {
    case themToMe  // Italian heard by phone mic → English spoken into the user's earbud.
    case meToThem  // English spoken by the user → Italian spoken out of the phone's loudspeaker.

    var sourceLocale: String {
        switch self {
        case .themToMe: return "it-IT"
        case .meToThem: return "en-US"
        }
    }

    var targetLocale: String {
        switch self {
        case .themToMe: return "en-US"
        case .meToThem: return "it-IT"
        }
    }

    var displayArrow: String {
        switch self {
        case .themToMe: return "🇮🇹 → 🇺🇸"
        case .meToThem: return "🇺🇸 → 🇮🇹"
        }
    }

    var sourceLanguageName: String {
        switch self {
        case .themToMe: return "Italian"
        case .meToThem: return "English"
        }
    }

    var targetLanguageName: String {
        switch self {
        case .themToMe: return "English"
        case .meToThem: return "Italian"
        }
    }

    mutating func flip() {
        self = (self == .themToMe) ? .meToThem : .themToMe
    }

    func flipped() -> ConversationDirection {
        (self == .themToMe) ? .meToThem : .themToMe
    }
}
