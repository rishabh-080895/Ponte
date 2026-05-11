import SwiftUI

struct DirectionToggle: View {
    let direction: ConversationDirection
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(direction.displayArrow)
                    .font(.system(size: 14, weight: .semibold))
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(Theme.terracotta.opacity(disabled ? 0.06 : 0.14))
            )
            .foregroundStyle(Theme.ink)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.6 : 1)
        .animation(.easeInOut(duration: 0.2), value: direction)
    }
}
