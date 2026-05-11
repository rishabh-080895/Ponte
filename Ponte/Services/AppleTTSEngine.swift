import Foundation
import AVFoundation

final class AppleTTSEngine: NSObject, TTSEngine, AVSpeechSynthesizerDelegate {
    private let synth = AVSpeechSynthesizer()
    private var continuation: CheckedContinuation<Void, Error>?
    private let lock = NSLock()

    // User can override the default voice choice from Settings.
    var preferredItalianVoiceID: String?
    var preferredEnglishVoiceID: String?

    override init() {
        super.init()
        synth.delegate = self
    }

    func speak(_ text: String, locale: String) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            self.setContinuation(cont)
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = resolveVoice(for: locale)
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            utterance.pitchMultiplier = 1.0
            utterance.preUtteranceDelay = 0
            utterance.postUtteranceDelay = 0
            synth.speak(utterance)
        }
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        resumeContinuationIfNeeded(with: .failure(CancellationError()))
    }

    private func setContinuation(_ cont: CheckedContinuation<Void, Error>) {
        lock.lock()
        defer { lock.unlock() }
        continuation = cont
    }

    private func resumeContinuationIfNeeded(with result: Result<Void, Error>) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        switch result {
        case .success: cont?.resume()
        case .failure(let e): cont?.resume(throwing: e)
        }
    }

    private func resolveVoice(for locale: String) -> AVSpeechSynthesisVoice? {
        let preferredID: String? = locale.hasPrefix("it") ? preferredItalianVoiceID : preferredEnglishVoiceID
        if let id = preferredID,
           let v = AVSpeechSynthesisVoice.speechVoices().first(where: { $0.identifier == id }) {
            return v
        }
        return AppleTTSEngine.bestVoice(for: locale)
    }

    // MARK: - AVSpeechSynthesizerDelegate

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                           didFinish utterance: AVSpeechUtterance) {
        resumeContinuationIfNeeded(with: .success(()))
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                           didCancel utterance: AVSpeechUtterance) {
        resumeContinuationIfNeeded(with: .failure(CancellationError()))
    }

    // MARK: - Voice helpers

    static func bestVoice(for locale: String) -> AVSpeechSynthesisVoice? {
        let langPrefix = String(locale.prefix(2))
        let candidates = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(langPrefix) }
        if let premium = candidates.first(where: { $0.quality == .premium }) { return premium }
        if let enhanced = candidates.first(where: { $0.quality == .enhanced }) { return enhanced }
        return AVSpeechSynthesisVoice(language: locale) ?? candidates.first
    }

    static func availableVoices(forLanguagePrefix prefix: String) -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(prefix) }
            .sorted { lhs, rhs in
                if lhs.quality.rawValue != rhs.quality.rawValue {
                    return lhs.quality.rawValue > rhs.quality.rawValue
                }
                return lhs.name < rhs.name
            }
    }
}
