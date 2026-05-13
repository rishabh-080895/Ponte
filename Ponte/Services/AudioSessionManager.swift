import Foundation
import AVFoundation
import Observation

@MainActor
@Observable
final class AudioSessionManager {
    var currentRouteDescription: String = "Unknown"
    var currentRouteIcon: String = "📱"
    var isEarpodsConnected: Bool = false
    // When true, Italian output plays through earpods instead of forcing speaker.
    var privateMode: Bool = false

    private var proxy: AudioSessionNotificationProxy?

    func activate() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord,
                                mode: .voiceChat,
                                options: [.defaultToSpeaker,
                                          .allowBluetooth,      // AirPods/BT HFP (mic + speaker)
                                          .allowBluetoothA2DP,
                                          .duckOthers,
                                          .mixWithOthers])
        try session.setActive(true, options: [])

        updateRouteDescription()

        let proxy = AudioSessionNotificationProxy { [weak self] in
            Task { @MainActor in self?.updateRouteDescription() }
        }
        self.proxy = proxy
        NotificationCenter.default.addObserver(
            proxy,
            selector: #selector(AudioSessionNotificationProxy.handle(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: session
        )
    }

    // Force audio to the phone's built-in loudspeaker so a partner standing
    // in front of the device can hear the Italian output, even when AirPods
    // are connected. Must be followed by `restoreDefaultRoute()` after the
    // utterance ends so the next English translation plays in the user's ear.
    func forceSpeakerOutput() throws {
        try AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
    }

    func restoreDefaultRoute() throws {
        try AVAudioSession.sharedInstance().overrideOutputAudioPort(.none)
    }

    // Re-activate the session after TTS, which can leave the session inactive.
    func reactivate() {
        try? AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
    }

    private func updateRouteDescription() {
        let route = AVAudioSession.sharedInstance().currentRoute
        let outputs = route.outputs
        let inputs = route.inputs
        let earportTypes: Set<AVAudioSession.Port> = [
            .headphones, .headsetMic, .bluetoothHFP, .bluetoothA2DP, .bluetoothLE
        ]
        // Check both outputs (AirPods, headphones) and inputs (wired EarPod mic shows as headsetMic).
        isEarpodsConnected = outputs.contains { earportTypes.contains($0.portType) }
                          || inputs.contains  { earportTypes.contains($0.portType) }

        guard let port = outputs.first else {
            currentRouteDescription = "Unknown"
            currentRouteIcon = "📱"
            return
        }
        switch port.portType {
        case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .airPlay:
            currentRouteIcon = "🎧"
            currentRouteDescription = port.portName
        case .headphones, .headsetMic:
            currentRouteIcon = "🎧"
            currentRouteDescription = port.portName
        case .builtInSpeaker:
            currentRouteIcon = "🔊"
            currentRouteDescription = "Speaker"
        case .builtInReceiver:
            currentRouteIcon = "📱"
            currentRouteDescription = "iPhone"
        default:
            currentRouteIcon = "📱"
            currentRouteDescription = port.portName
        }

        // Reset private mode when earpods are disconnected.
        if !isEarpodsConnected { privateMode = false }
    }
}

// NSObject shim so we can register for NotificationCenter notifications while
// keeping AudioSessionManager isolated to MainActor.
private final class AudioSessionNotificationProxy: NSObject {
    let onChange: () -> Void
    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }
    @objc func handle(_ note: Notification) {
        onChange()
    }
}
