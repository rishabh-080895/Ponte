import Foundation

enum TranslationError: Error, LocalizedError {
    case missingAPIKey
    case network(Error)
    case httpStatus(Int, String)
    case decoding(Error)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Anthropic API key not configured. Copy Config.xcconfig.example to Config.xcconfig and paste your real key."
        case .network(let e):
            return "Network error: \(e.localizedDescription)"
        case .httpStatus(let code, let body):
            return "Translation API error (\(code)): \(body)"
        case .decoding(let e):
            return "Could not parse translation response: \(e.localizedDescription)"
        case .emptyResponse:
            return "Empty translation response."
        }
    }
}

final class TranslationService {
    private let session: URLSession
    private let model: String
    private let personalityLoader: PersonalitySkillLoader

    // Cached once — reading from Bundle.main on every request is wasteful.
    private lazy var cachedAPIKey: Result<String, TranslationError> = {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "ANTHROPIC_API_KEY") as? String,
              !key.isEmpty, !key.contains("REPLACE_ME") else {
            return .failure(.missingAPIKey)
        }
        return .success(key)
    }()

    init(personalityLoader: PersonalitySkillLoader,
         model: String = "claude-haiku-4-5-20251001",
         session: URLSession = .shared) {
        self.personalityLoader = personalityLoader
        self.model = model
        self.session = session
    }

    func translate(_ text: String, direction: ConversationDirection) async throws -> String {
        let apiKey = try cachedAPIKey.get()
        let systemText = systemPrompt(for: direction)

        let body = ClaudeRequest(
            model: model,
            max_tokens: 300,
            system: [SystemBlock(text: systemText)],
            messages: [ClaudeMessage(role: "user", content: text)]
        )

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: makeRequest(body: body, apiKey: apiKey))
        } catch {
            throw TranslationError.network(error)
        }

        guard let http = response as? HTTPURLResponse else { throw TranslationError.emptyResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw TranslationError.httpStatus(http.statusCode, body)
        }

        do {
            let decoded = try JSONDecoder().decode(ClaudeResponse.self, from: data)
            let joined = decoded.content
                .filter { $0.type == "text" }
                .compactMap { $0.text }
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !joined.isEmpty else { throw TranslationError.emptyResponse }
            return Self.stripWrappingQuotes(joined)
        } catch let err as TranslationError {
            throw err
        } catch {
            throw TranslationError.decoding(error)
        }
    }

    // Sends a minimal request at app launch to:
    // 1. Establish the TCP + TLS connection so the first real translate() call skips it.
    // 2. Prime the prompt cache for both directions so cache_control hits immediately.
    func warmUp() {
        guard case .success(let apiKey) = cachedAPIKey else { return }
        for direction in ConversationDirection.allCases {
            let body = ClaudeRequest(
                model: model,
                max_tokens: 1,
                system: [SystemBlock(text: systemPrompt(for: direction))],
                messages: [ClaudeMessage(role: "user", content: "Hi")]
            )
            let req = makeRequest(body: body, apiKey: apiKey)
            Task {
                _ = try? await session.data(for: req)
            }
        }
    }

    // MARK: - Private

    private func makeRequest(body: ClaudeRequest, apiKey: String) -> URLRequest {
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.addValue("application/json",          forHTTPHeaderField: "content-type")
        req.addValue("2023-06-01",                forHTTPHeaderField: "anthropic-version")
        req.addValue(apiKey,                      forHTTPHeaderField: "x-api-key")
        req.addValue("prompt-caching-2024-07-31", forHTTPHeaderField: "anthropic-beta")
        req.timeoutInterval = 30
        req.httpBody = try? JSONEncoder().encode(body)
        return req
    }

    private func systemPrompt(for direction: ConversationDirection) -> String {
        switch direction {
        case .themToMe:  return italianToEnglishPrompt
        case .meToThem:  return englishToItalianPrompt(profile: personalityLoader.currentProfile)
        }
    }

    private var italianToEnglishPrompt: String {
        """
        You are a live voice translator. Translate the Italian message below into natural, conversational English suitable to be spoken aloud.

        Rules:
        - Output ONLY the English translation. No quotes, no explanation, no preface.
        - Match the tone and register (formal/informal) of the original.
        - Preserve names, places, and numbers exactly.
        - If the input is ambiguous, pick the most common interpretation. Do not ask for clarification.
        - Keep it the same rough length as the input.
        """
    }

    private func englishToItalianPrompt(profile: LoadedPersonality) -> String {
        """
        You are a live voice translator. Translate the English message below into natural, conversational Italian suitable to be spoken aloud.

        This message is being spoken by a specific person. Preserve their personality, tone, and vocabulary as described in the personality profile below. The Italian should sound like *they* are speaking, not like a generic translator.

        === PERSONALITY PROFILE ===
        \(profile.skillBody)

        === VOCABULARY PREFERENCES ===
        \(profile.vocabulary)

        === AVOID ===
        \(profile.avoid)

        === EXAMPLE TRANSLATIONS ===
        \(profile.examples)

        Rules:
        - Output ONLY the Italian translation. No quotes, no explanation, no preface.
        - Match the register implied by the context (family = informal tu; business = formal Lei unless profile says otherwise).
        - Preserve names, places, and numbers exactly.
        - Keep it roughly the same length as the input.
        """
    }

    private static func stripWrappingQuotes(_ s: String) -> String {
        var t = s
        let pairs: [(Character, Character)] = [("\"", "\""), ("\u{201C}", "\u{201D}"), ("'", "'"), ("«", "»")]
        for (open, close) in pairs {
            if t.first == open, t.last == close, t.count >= 2 {
                t = String(t.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }
        return t
    }
}

// MARK: - Codable types

private struct ClaudeRequest: Encodable {
    let model: String
    let max_tokens: Int
    let system: [SystemBlock]
    let messages: [ClaudeMessage]
}

// Structured system block with cache_control so the prompt is cached server-side
// after the first request, cutting API latency ~80% on subsequent calls.
private struct SystemBlock: Encodable {
    let type: String = "text"
    let text: String
    let cache_control: CacheControl = CacheControl()

    struct CacheControl: Encodable {
        let type: String = "ephemeral"
    }
}

private struct ClaudeMessage: Encodable {
    let role: String
    let content: String
}

private struct ClaudeResponse: Decodable {
    let content: [ContentBlock]
    struct ContentBlock: Decodable {
        let type: String
        let text: String?
    }
}
