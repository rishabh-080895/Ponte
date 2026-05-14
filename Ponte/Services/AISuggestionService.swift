import Foundation

struct PhraseSuggestion: Identifiable {
    let id: UUID
    let icon: String
    let title: String
    let italianPreview: String
    let fullItalian: String
    let fullEnglish: String

    init(id: UUID = UUID(), icon: String, title: String,
         italianPreview: String, fullItalian: String, fullEnglish: String) {
        self.id = id
        self.icon = icon
        self.title = title
        self.italianPreview = italianPreview
        self.fullItalian = fullItalian
        self.fullEnglish = fullEnglish
    }
}

final class AISuggestionService {
    private let session: URLSession

    private lazy var cachedAPIKey: Result<String, Error> = {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "ANTHROPIC_API_KEY") as? String,
              !key.isEmpty, !key.contains("REPLACE_ME") else {
            return .failure(NSError(domain: "AISuggestion", code: -1,
                                    userInfo: [NSLocalizedDescriptionKey: "Missing API key"]))
        }
        return .success(key)
    }()

    init(session: URLSession = .shared) {
        self.session = session
    }

    func suggest(recentTranscript: String, itineraryContext: String) async throws -> [PhraseSuggestion] {
        let apiKey = try cachedAPIKey.get()

        var contextParts: [String] = []
        if !itineraryContext.isEmpty {
            contextParts.append("Upcoming itinerary stop: \(itineraryContext)")
        }
        if !recentTranscript.isEmpty {
            contextParts.append("Recent conversation:\n\(recentTranscript)")
        }
        let context = contextParts.isEmpty
            ? "An English-speaking tourist navigating everyday situations in Italy."
            : contextParts.joined(separator: "\n\n")

        let prompt = """
        You are helping an English-speaking tourist in Italy. Based on the context below, suggest exactly 4 helpful Italian phrases they are likely to need next.

        Context:
        \(context)

        Respond with a JSON array of exactly 4 objects. Each object must have these exact keys:
        - "icon": an SF Symbols name fitting the phrase (e.g. "fork.knife", "cart", "map", "bed.double", "tram.fill", "wineglass", "leaf", "person.fill", "creditcard")
        - "title": short English description, max 5 words
        - "italianPreview": first 5–7 words of the Italian phrase followed by "…"
        - "fullItalian": complete Italian phrase to speak aloud
        - "fullEnglish": complete English equivalent

        Respond ONLY with the JSON array, no markdown, no extra text.
        """

        let body: [String: Any] = [
            "model": "claude-haiku-4-5-20251001",
            "max_tokens": 700,
            "messages": [["role": "user", "content": prompt]]
        ]

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw NSError(domain: "AISuggestion", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "API request failed"])
        }

        struct ClaudeContent: Decodable { let type: String; let text: String }
        struct ClaudeResponse: Decodable { let content: [ClaudeContent] }
        let claudeResp = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        guard let text = claudeResp.content.first(where: { $0.type == "text" })?.text else {
            throw NSError(domain: "AISuggestion", code: -3,
                          userInfo: [NSLocalizedDescriptionKey: "Empty response"])
        }

        // Strip possible markdown code fence
        let jsonText = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        struct DTO: Decodable {
            let icon: String
            let title: String
            let italianPreview: String
            let fullItalian: String
            let fullEnglish: String
        }
        let dtos = try JSONDecoder().decode([DTO].self, from: Data(jsonText.utf8))
        return dtos.map {
            PhraseSuggestion(icon: $0.icon, title: $0.title,
                             italianPreview: $0.italianPreview,
                             fullItalian: $0.fullItalian,
                             fullEnglish: $0.fullEnglish)
        }
    }
}
