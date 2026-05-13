import SwiftUI

struct BigMicButton: View {
    let state: ConversationState
    let disabled: Bool
    let action: () -> Void

    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(fill)
                    .frame(width: 96, height: 96)
                    .shadow(color: fill.opacity(0.4), radius: state.isListening ? 18 : 8, y: 3)
                    .scaleEffect(pulse ? 1.06 : 1.0)
                    .animation(
                        pulse
                            ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true)
                            : .default,
                        value: pulse
                    )

                icon
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
        .onChange(of: state.isListening) { _, isListening in pulse = isListening }
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var icon: some View {
        switch state {
        case .idle:
            Image(systemName: "mic.fill")
        case .listeningItalian, .listeningEnglish:
            Image(systemName: "waveform")
        case .translatingToEnglish, .translatingToItalian:
            ProgressView().tint(.white)
        case .speakingEnglish, .speakingItalian:
            Image(systemName: "speaker.wave.2.fill")
        case .pendingConfirmation:
            Image(systemName: "checkmark")
        }
    }

    private var fill: Color {
        switch state {
        case .idle: return Theme.terracotta
        case .listeningItalian, .listeningEnglish: return Color(red: 0.82, green: 0.34, blue: 0.2)
        case .translatingToEnglish, .translatingToItalian: return Color(red: 0.55, green: 0.28, blue: 0.18)
        case .speakingEnglish, .speakingItalian: return Color(red: 0.36, green: 0.50, blue: 0.42)
        case .pendingConfirmation: return Color(red: 0.22, green: 0.53, blue: 0.34)
        }
    }

    private var accessibilityText: String {
        switch state {
        case .idle: return "Start listening"
        case .listeningItalian, .listeningEnglish: return "Finish and translate"
        case .translatingToEnglish, .translatingToItalian: return "Translating"
        case .speakingEnglish, .speakingItalian: return "Speaking"
        case .pendingConfirmation: return "Review translation"
        }
    }
}
