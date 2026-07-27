import SwiftUI
import SomaCore

/// The three navigation styles of the reference remote.
enum NavPadMode: String, CaseIterable, Identifiable {
    case dpad, trackpad, numpad

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .dpad:     return "dpad.fill"
        case .trackpad: return "rectangle.and.hand.point.up.left.fill"
        case .numpad:   return "circle.grid.3x3.fill"
        }
    }

    var label: String {
        switch self {
        case .dpad:     return "D-pad"
        case .trackpad: return "Trackpad"
        case .numpad:   return "Number pad"
        }
    }
}

/// Navigation area: D-pad ring, swipe trackpad or number pad, with a small
/// sunken mode switcher underneath.
struct NavigationPadView: View {
    let onKey: (RemoteCommand) -> Void

    @State private var mode: NavPadMode = .dpad

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                switch mode {
                case .dpad:     DPadView(onKey: onKey)
                case .trackpad: TrackpadView(onKey: onKey)
                case .numpad:   NumberPadView(onKey: onKey)
                }
            }
            .frame(minHeight: 234)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: mode)

            PadModeSwitcher(mode: $mode)
        }
    }
}

/// Circular D-pad — a raised disc with four chevrons and a center OK dot.
struct DPadView: View {
    let onKey: (RemoteCommand) -> Void

    private let size: CGFloat = 228
    private let centerSize: CGFloat = 82

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                .softShadow()

            arrow(.up,    "chevron.up",    "Up")   .offset(y: -size * 0.335)
            arrow(.down,  "chevron.down",  "Down") .offset(y: size * 0.335)
            arrow(.left,  "chevron.left",  "Left") .offset(x: -size * 0.335)
            arrow(.right, "chevron.right", "Right").offset(x: size * 0.335)

            Button {
                SoundEffects.shared.play(.click)
                onKey(.ok)
            } label: {
                Circle()
                    .fill(Theme.textPrimary)
                    .frame(width: 14, height: 14)
                    .frame(width: centerSize, height: centerSize)
                    .contentShape(Circle())
            }
            .buttonStyle(CenterKeyStyle())
            .accessibilityLabel("OK")
        }
        .frame(width: size, height: size)
    }

    private func arrow(_ key: RemoteCommand, _ symbol: String, _ label: String) -> some View {
        Button {
            SoundEffects.shared.play(.click)
            onKey(key)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Theme.textMuted)
                .frame(width: 64, height: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(DPadArrowStyle())
        .accessibilityLabel(label)
    }
}

/// Center OK key — a subtly sunken disc inside the D-pad ring.
private struct CenterKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: configuration.isPressed
                                ? [Theme.facePressedTop, Theme.facePressedBottom]
                                : [Theme.faceBottom, Theme.faceTop],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(Circle().strokeBorder(Theme.shadowDark.opacity(0.3), lineWidth: 1))
            )
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.24, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

private struct DPadArrowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.8 : 1)
            .opacity(configuration.isPressed ? 0.5 : 1)
            .animation(.spring(response: 0.24, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

/// Swipe surface — swipe to navigate, tap for OK.
struct TrackpadView: View {
    let onKey: (RemoteCommand) -> Void

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.radiusHero, style: .continuous)
            .fill(
                LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                               startPoint: .topLeading,
                               endPoint: .bottomTrailing)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusHero, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
            )
            .softShadow()
            .frame(maxWidth: .infinity)
            .frame(height: 234)
            .overlay {
                VStack(spacing: 4) {
                    Text("Swipe to navigate")
                        .font(Theme.ui(15, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    Text("Tap for ‘OK’")
                        .font(Theme.ui(13, weight: .medium))
                        .foregroundColor(Theme.textMuted)
                }
                .allowsHitTesting(false)
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.radiusHero, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        SoundEffects.shared.play(.click)
                        onKey(direction(for: value.translation))
                    }
            )
            .accessibilityLabel("Trackpad — swipe to navigate, tap for OK")
    }

    private func direction(for translation: CGSize) -> RemoteCommand {
        let dx = translation.width, dy = translation.height
        guard max(abs(dx), abs(dy)) > 24 else { return .ok }
        if abs(dx) > abs(dy) {
            return dx > 0 ? .right : .left
        }
        return dy > 0 ? .down : .up
    }
}

/// Digit grid with Pre-Ch and Ch-List, for direct channel entry.
struct NumberPadView: View {
    let onKey: (RemoteCommand) -> Void

    private let keySize: CGFloat = 64

    var body: some View {
        VStack(spacing: 14) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 18) {
                    ForEach(1...3, id: \.self) { col in
                        digitKey(row * 3 + col)
                    }
                }
            }
            HStack(spacing: 18) {
                textKey("Pre-Ch") { onKey(.preChannel) }
                digitKey(0)
                textKey("Ch-List") { onKey(.channelList) }
            }
        }
    }

    private func digitKey(_ digit: Int) -> some View {
        Button {
            onKey(.digit(Character("\(digit)")))
        } label: {
            Text("\(digit)")
                .font(Theme.ui(20, weight: .semibold))
                .frame(width: keySize, height: keySize)
        }
        .buttonStyle(RemoteTileStyle(circular: true))
    }

    private func textKey(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Theme.ui(12, weight: .semibold))
                .minimumScaleFactor(0.7)
                .frame(width: keySize, height: keySize)
        }
        .buttonStyle(RemoteTileStyle(circular: true))
    }
}

/// Sunken capsule with one raised dot per mode.
struct PadModeSwitcher: View {
    @Binding var mode: NavPadMode

    var body: some View {
        HStack(spacing: 8) {
            ForEach(NavPadMode.allCases) { item in
                Button {
                    SoundEffects.shared.play(.click)
                    mode = item
                } label: {
                    Image(systemName: item.symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(mode == item ? Theme.accent : Theme.textSubtle)
                        .frame(width: 44, height: 32)
                        .background {
                            if mode == item {
                                Capsule(style: .continuous)
                                    .fill(
                                        LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                                                       startPoint: .topLeading,
                                                       endPoint: .bottomTrailing)
                                    )
                                    .softShadow()
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.label)
            }
        }
        .padding(5)
        .background(InsetWell(shape: Capsule(style: .continuous)))
        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: mode)
    }
}
