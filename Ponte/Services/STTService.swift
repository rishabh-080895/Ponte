import Foundation
import Speech
import AVFoundation
import Observation

enum STTError: Error, LocalizedError {
    case permissionDenied
    case recognizerUnavailable(locale: String)
    case engineFailure(Error)
    case recognitionFailure(Error)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Speech recognition permission denied. Enable it in iPhone Settings → Privacy → Speech Recognition."
        case .recognizerUnavailable(let locale):
            return "Speech recognition for \(locale) is unavailable on this device."
        case .engineFailure(let e):
            return "Audio engine error: \(e.localizedDescription)"
        case .recognitionFailure(let e):
            return "Speech recognition error: \(e.localizedDescription)"
        }
    }
}

@MainActor
@Observable
final class STTService {
    var liveTranscript: String = ""
    var isListening: Bool = false

    // Fired exactly once per listening session when a final transcript is available.
    var onFinalized: ((String) -> Void)?
    var onError: ((STTError) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var hasDelivered = false

    static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
    }

    static func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { cont in
            AVAudioApplication.requestRecordPermission { granted in
                cont.resume(returning: granted)
            }
        }
    }

    func startListening(locale: String) throws {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            throw STTError.permissionDenied
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)),
              recognizer.isAvailable else {
            throw STTError.recognizerUnavailable(locale: locale)
        }

        liveTranscript = ""
        hasDelivered = false

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.recognitionRequest = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        // Capture the request locally so the audio-queue tap doesn't reach back
        // through `self` (which is MainActor-isolated) on each buffer.
        // `SFSpeechAudioBufferRecognitionRequest.append(_:)` is safe to call from
        // any thread.
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            cleanup()
            throw STTError.engineFailure(error)
        }

        isListening = true

        self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let result {
                    let txt = result.bestTranscription.formattedString
                    self.liveTranscript = txt
                    if result.isFinal {
                        self.deliver(txt)
                        return
                    }
                }
                if let error {
                    let ns = error as NSError
                    // kAFAssistantErrorDomain 203 = "retry / no speech" often fires
                    // when endAudio() is called on silence. Treat accumulated text as final.
                    if ns.domain == "kAFAssistantErrorDomain", ns.code == 203 {
                        self.deliver(self.liveTranscript)
                    } else if !self.hasDelivered {
                        self.hasDelivered = true
                        self.cleanup()
                        self.onError?(.recognitionFailure(error))
                    }
                }
            }
        }
    }

    // Ask the recognizer to finalize and deliver the final transcript.
    // Idempotent; safe to call multiple times.
    func stopListening() {
        recognitionRequest?.endAudio()
    }

    func cancel() {
        recognitionTask?.cancel()
        hasDelivered = true
        cleanup()
    }

    private func deliver(_ text: String) {
        guard !hasDelivered else { return }
        hasDelivered = true
        cleanup()
        onFinalized?(text)
    }

    private func cleanup() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest = nil
        recognitionTask = nil
        isListening = false
    }
}
