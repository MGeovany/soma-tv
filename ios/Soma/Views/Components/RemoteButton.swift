import SwiftUI

/// Circular soft-UI key: SF Symbol with a small caption inside the disc.
struct RemoteButton: View {
    let symbol: String
    var label: String? = nil
    var tint: RemoteButtonTint = .neutral
    var size: CGFloat = 62
    let action: () -> Void

    init(symbol: String, label: String? = nil, prominent: Bool = false,
         tint: RemoteButtonTint = .neutral, size: CGFloat = 62,
         action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.tint = prominent ? .accent : tint
        self.size = size
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: label == nil ? 20 : 17, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                if let label {
                    Text(label)
                        .font(Theme.caption(9, weight: .medium))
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

/// Capsule soft-UI key: icon + text, like the Mute / Exit / Back / Home
/// keys of the reference remote.
struct PillButton: View {
    let symbol: String
    let label: String
    var tint: RemoteButtonTint = .neutral
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                Text(label)
                    .font(Theme.ui(12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 4)
        }
        .buttonStyle(PillKeyStyle(tint: tint))
        .accessibilityLabel(label)
    }
}

/// Capsule variant of the soft key style.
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
            .opacity(1)
    }
}
