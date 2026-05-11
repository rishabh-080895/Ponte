import Foundation

// Abstraction over text-to-speech engines so we can swap Apple's built-in
// synthesizer for a higher-quality engine (e.g. ElevenLabs with a cloned
// voice) without touching the rest of the app.
protocol TTSEngine: AnyObject {
    // Returns when the utterance has finished playing.
    // Throws CancellationError if `stop()` is called during playback.
    func speak(_ text: String, locale: String) async throws

    // Abort any in-flight utterance immediately.
    func stop()
}
