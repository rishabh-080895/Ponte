import Foundation

// Stretch-feature placeholder. v1 stub so the protocol has two concrete
// implementations and swapping engines doesn't require shotgun refactoring.
// When implemented, this engine will let users clone their own voice for the
// Italian output — so their uncle hears them, not a generic TTS robot.
final class ElevenLabsTTSEngine: TTSEngine {
    struct Config {
        var apiKey: String
        var voiceID: String
        var modelID: String = "eleven_multilingual_v2"
    }

    private let config: Config

    init(config: Config) {
        self.config = config
    }

    func speak(_ text: String, locale: String) async throws {
        // TODO (v2):
        //  1. POST https://api.elevenlabs.io/v1/text-to-speech/{voiceID} with model_id and text.
        //  2. Stream MP3 bytes back into AVAudioPlayer or AVAudioEngine.
        //  3. Await playback completion via AVAudioPlayerDelegate.
        throw NSError(
            domain: "ElevenLabsTTSEngine",
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "ElevenLabs engine not implemented in v1. Use AppleTTSEngine."]
        )
    }

    func stop() {
        // no-op until implemented
    }
}
