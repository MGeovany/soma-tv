import SwiftUI
import SomaCore

/// Vertical soft-UI rocker — one raised capsule with a key at each end and a
/// label in the middle (the VOL / CH rockers of the reference remote).
struct RockerView: View {
    let label: String
    let topSymbol: String
    let bottomSymbol: String
    let onTop: () -> Void
    let onBottom: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            segment(symbol: topSymbol, action: onTop)
            Text(label)
                .font(Theme.ui(13, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .frame(height: 30)
            segment(symbol: bottomSymbol, action: onBottom)
        }
        .frame(width: 64)
        .background(
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
                )
                .softShadow()
        )
    }

    private func segment(symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            SoundEffects.shared.play(.click)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .frame(width: 64, height: 52)
                .contentShape(Capsule())
        }
        .buttonStyle(RockerSegmentStyle())
    }
}

/// Press feedback for a rocker end — the icon sinks without moving the capsule.
private struct RockerSegmentStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.82 : 1)
            .opacity(configuration.isPressed ? 0.55 : (isEnabled ? 1 : 0.45))
            .animation(.spring(response: 0.24, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

/// Volume rocker: + / VOL / −.
struct VolumeRocker: View {
    let onKey: (RemoteCommand) -> Void

    var body: some View {
        RockerView(label: "VOL", topSymbol: "plus", bottomSymbol: "minus",
                   onTop: { onKey(.volumeUp) },
                   onBottom: { onKey(.volumeDown) })
    }
}

/// Channel rocker: ∧ / CH / ∨.
struct ChannelRocker: View {
    let onKey: (RemoteCommand) -> Void

    var body: some View {
        RockerView(label: "CH", topSymbol: "chevron.up", bottomSymbol: "chevron.down",
                   onTop: { onKey(.channelUp) },
                   onBottom: { onKey(.channelDown) })
    }
}
