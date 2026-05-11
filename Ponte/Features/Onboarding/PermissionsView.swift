import SwiftUI
import UIKit
import AVFoundation
import Speech

struct PermissionsView: View {
    @State private var micStatus: AVAudioApplication.recordPermission = AVAudioApplication.shared.recordPermission
    @State private var speechStatus: SFSpeechRecognizerAuthorizationStatus = SFSpeechRecognizer.authorizationStatus()

    let onReady: () -> Void

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer().frame(height: 40)

                VStack(spacing: 6) {
                    Text("Ponte")
                        .font(.system(size: 46, weight: .semibold, design: .serif))
                        .foregroundStyle(Theme.ink)
                    Text("A bridge between voices.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer().frame(height: 10)

                VStack(alignment: .leading, spacing: 14) {
                    Text("Ponte needs permission to:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    PermissionRow(
                        title: "Use the microphone",
                        subtitle: "To hear the conversation.",
                        granted: micStatus == .granted,
                        denied: micStatus == .denied,
                        action: requestMic
                    )
                    PermissionRow(
                        title: "Use speech recognition",
                        subtitle: "To transcribe Italian and English.",
                        granted: speechStatus == .authorized,
                        denied: speechStatus == .denied || speechStatus == .restricted,
                        action: requestSpeech
                    )
                }
                .padding(.horizontal, 20)

                if anyDenied {
                    Button {
                        openSettings()
                    } label: {
                        Label("Open iPhone Settings", systemImage: "gear")
                            .font(.callout)
                    }
                    .padding(.top, 6)
                }

                Spacer()

                Button(action: onReady) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(allGranted ? Theme.terracotta : Theme.terracotta.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!allGranted)
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }

    private var allGranted: Bool {
        micStatus == .granted && speechStatus == .authorized
    }

    private var anyDenied: Bool {
        micStatus == .denied || speechStatus == .denied || speechStatus == .restricted
    }

    private func requestMic() {
        AVAudioApplication.requestRecordPermission { granted in
            DispatchQueue.main.async {
                micStatus = granted ? .granted : .denied
            }
        }
    }

    private func requestSpeech() {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                speechStatus = status
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

private struct PermissionRow: View {
    let title: String
    let subtitle: String
    let granted: Bool
    let denied: Bool
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .font(.title2)
                .frame(width: 28, alignment: .center)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted && !denied {
                Button("Grant", action: action)
                    .buttonStyle(.bordered)
                    .tint(Theme.terracotta)
            } else if denied {
                Text("Denied").font(.caption).foregroundStyle(.red)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12).fill(Theme.paper)
        )
    }

    private var icon: String {
        if granted { return "checkmark.circle.fill" }
        if denied { return "xmark.octagon.fill" }
        return "circle"
    }

    private var iconColor: Color {
        if granted { return .green }
        if denied { return .red }
        return .secondary
    }
}
