import SwiftUI

private struct DisabledDim: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    func body(content: Content) -> some View {
        content
            .opacity(isEnabled ? 1 : 0.45)
            .saturation(isEnabled ? 1 : 0.4)
    }
}

private extension View {
    func dimWhenDisabled() -> some View { modifier(DisabledDim()) }
}

private struct PressSound: ViewModifier {
    let pressed: Bool
    @Environment(\.isEnabled) private var isEnabled

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content.onChange(of: pressed) { _, now in fire(now) }
        } else {
            content.onChange(of: pressed) { now in fire(now) }
        }
    }

    private func fire(_ now: Bool) {
        if now && isEnabled { SoundEffects.shared.play(.click) }
    }
}

private struct HoverSound: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.onHover { hovering in
            if hovering && isEnabled { SoundEffects.shared.play(.hover) }
        }
    }
}

private extension View {
    func keyboardSound(pressed: Bool) -> some View {
        modifier(PressSound(pressed: pressed)).modifier(HoverSound())
    }
}

/// Soft-UI press: the key sinks in place — shadows collapse into the surface
/// and the face darkens slightly. No vertical travel, just a gentle scale.
struct Key3DStyle: ButtonStyle {
    var tint: RemoteButtonTint = .neutral
    var circular: Bool = false
    var depth: CGFloat = 0 // kept for call-site compatibility

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(tint.labelColor)
            .background(
                GlassButtonBackground(
                    cornerRadius: Theme.radiusButton,
                    tint: tint,
                    circular: circular,
                    pressed: configuration.isPressed
                )
            )
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.7),
                       value: configuration.isPressed)
            .dimWhenDisabled()
            .keyboardSound(pressed: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(13, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                GlassButtonBackground(
                    cornerRadius: 999,
                    tint: .accent,
                    pressed: configuration.isPressed
                )
            )
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.7),
                       value: configuration.isPressed)
            .dimWhenDisabled()
            .keyboardSound(pressed: configuration.isPressed)
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(13, weight: .medium))
            .foregroundColor(Theme.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                GlassButtonBackground(
                    cornerRadius: 999,
                    tint: .neutral,
                    pressed: configuration.isPressed
                )
            )
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.7),
                       value: configuration.isPressed)
            .dimWhenDisabled()
            .keyboardSound(pressed: configuration.isPressed)
    }
}

struct RemoteTileStyle: ButtonStyle {
    var tint: RemoteButtonTint = .neutral
    var circular: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        Key3DStyle(tint: tint, circular: circular)
            .makeBody(configuration: configuration)
    }
}

struct Chip: View {
    let title: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: {
            SoundEffects.shared.play(.click)
            action()
        }) {
            Text(title)
                .font(Theme.ui(11, weight: .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
        }
        .buttonStyle(Key3DStyle(tint: isActive ? .accent : .neutral))
        .onHover { if $0 { SoundEffects.shared.play(.hover) } }
    }
}
