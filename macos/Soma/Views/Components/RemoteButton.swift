import SwiftUI

struct RemoteButton: View {
    let symbol: String
    var label: String? = nil
    var tint: RemoteButtonTint = .neutral
    var size: CGFloat = 48
    let action: () -> Void

    init(symbol: String, label: String? = nil, prominent: Bool = false,
         tint: RemoteButtonTint = .neutral, size: CGFloat = 48,
         action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.tint = prominent ? .accent : tint
        self.size = size
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.system(size: label == nil ? 16 : 14, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                if let label {
                    Text(label)
                        .font(Theme.caption(8, weight: .medium))
                        .foregroundColor(tint == .accent ? .white.opacity(0.9) : Theme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(RemoteTileStyle(tint: tint, circular: true))
        .accessibilityLabel(label ?? symbol)
    }
}

struct PillButton: View {
    let symbol: String
    let label: String
    var tint: RemoteButtonTint = .neutral
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                Text(label)
                    .font(Theme.ui(10, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 34)
            .padding(.horizontal, 2)
        }
        .buttonStyle(PillKeyStyle(tint: tint))
        .accessibilityLabel(label)
    }
}

struct PillKeyStyle: ButtonStyle {
    var tint: RemoteButtonTint = .neutral

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(tint.labelColor)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: tint.faceColors(pressed: configuration.isPressed),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(configuration.isPressed ? 0.35 : 0.9),
                                          lineWidth: 1)
                    )
                    .softShadow(pressed: configuration.isPressed)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}
