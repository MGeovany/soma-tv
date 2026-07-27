import SwiftUI
import SomaCore

struct RockerView: View {
    let label: String
    let topSymbol: String
    let bottomSymbol: String
    let onTop: () -> Void
    let onBottom: () -> Void
    var width: CGFloat = 52

    var body: some View {
        VStack(spacing: 0) {
            segment(symbol: topSymbol, action: onTop)
            Text(label)
                .font(Theme.ui(11, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .frame(height: 24)
            segment(symbol: bottomSymbol, action: onBottom)
        }
        .frame(width: width)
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
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .frame(width: width, height: 42)
                .contentShape(Capsule())
        }
        .buttonStyle(RockerSegmentStyle())
    }
}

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

struct VolumeRocker: View {
    let onKey: (RemoteCommand) -> Void

    var body: some View {
        RockerView(label: "VOL", topSymbol: "plus", bottomSymbol: "minus",
                   onTop: { onKey(.volumeUp) },
                   onBottom: { onKey(.volumeDown) })
    }
}

struct ChannelRocker: View {
    let onKey: (RemoteCommand) -> Void

    var body: some View {
        RockerView(label: "CH", topSymbol: "chevron.up", bottomSymbol: "chevron.down",
                   onTop: { onKey(.channelUp) },
                   onBottom: { onKey(.channelDown) })
    }
}

struct ChannelControlsView: View {
    let onKey: (RemoteCommand) -> Void
    let onChannel: (String) -> Void

    @State private var channel = ""

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                RemoteButton(symbol: "chevron.down.circle", label: "Ch −", size: 44) { onKey(.channelDown) }
                RemoteButton(symbol: "list.bullet", label: "List", size: 44) { onKey(.channelList) }
                RemoteButton(symbol: "chevron.up.circle", label: "Ch +", size: 44) { onKey(.channelUp) }
            }
            HStack(spacing: 6) {
                TextField("Channel no.", text: $channel)
                    .font(Theme.mono(12))
                    .glassField()
                    .onSubmit(go)
                Button("Go", action: go)
                    .buttonStyle(GhostButtonStyle())
                    .disabled(channel.isEmpty)
            }
        }
    }

    private func go() {
        onChannel(channel)
        channel = ""
    }
}

struct VolumeChannelView: View {
    let onKey: (RemoteCommand) -> Void
    let onChannel: (String) -> Void

    var body: some View {
        VStack(spacing: 8) {
            VolumeRocker(onKey: onKey)
            ChannelControlsView(onKey: onKey, onChannel: onChannel)
        }
    }
}
