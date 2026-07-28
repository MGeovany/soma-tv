import SwiftUI
import SomaCore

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

struct NavigationPadView: View {
    let onKey: (RemoteCommand) -> Void
    var compact: Bool = false

    @State private var mode: NavPadMode = .dpad

    private var padHeight: CGFloat { compact ? 190 : 210 }

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                switch mode {
                case .dpad:     DPadView(onKey: onKey, compact: compact)
                case .trackpad: TrackpadView(onKey: onKey, compact: compact)
                case .numpad:   NumberPadView(onKey: onKey, compact: compact)
                }
            }
            .frame(minHeight: padHeight)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: mode)

            PadModeSwitcher(mode: $mode)
        }
    }
}

struct DPadView: View {
    let onKey: (RemoteCommand) -> Void
    var compact: Bool = false

    private var size: CGFloat { compact ? 188 : 210 }
    private var centerSize: CGFloat { compact ? 68 : 76 }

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

            arrow(.up,    "chevron.up",    .upArrow,    "Up")   .offset(y: -size * 0.335)
            arrow(.down,  "chevron.down",  .downArrow,  "Down") .offset(y: size * 0.335)
            arrow(.left,  "chevron.left",  .leftArrow,  "Left") .offset(x: -size * 0.335)
            arrow(.right, "chevron.right", .rightArrow, "Right").offset(x: size * 0.335)

            Button {
                SoundEffects.shared.play(.click)
                onKey(.ok)
            } label: {
                Circle()
                    .fill(Theme.textPrimary)
                    .frame(width: 12, height: 12)
                    .frame(width: centerSize, height: centerSize)
                    .contentShape(Circle())
            }
            .buttonStyle(CenterKeyStyle())
            .keyboardShortcut(.return, modifiers: [])
            .accessibilityLabel("OK")
        }
        .frame(width: size, height: size)
    }

    private func arrow(_ key: RemoteCommand, _ symbol: String, _ shortcut: KeyEquivalent,
                       _ label: LocalizedStringKey) -> some View {
        Button {
            SoundEffects.shared.play(.click)
            onKey(key)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textMuted)
                .frame(width: 52, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(DPadArrowStyle())
        .keyboardShortcut(shortcut, modifiers: [])
        .accessibilityLabel(label)
    }
}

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

struct TrackpadView: View {
    let onKey: (RemoteCommand) -> Void
    var compact: Bool = false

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
            .frame(height: compact ? 190 : 210)
            .overlay {
                VStack(spacing: 3) {
                    Text("Drag to navigate")
                        .font(Theme.ui(compact ? 12 : 14, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    Text("Click for OK")
                        .font(Theme.ui(compact ? 10 : 12, weight: .medium))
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
            .accessibilityLabel("Trackpad — drag to navigate, click for OK")
    }

    private func direction(for translation: CGSize) -> RemoteCommand {
        let dx = translation.width, dy = translation.height
        guard max(abs(dx), abs(dy)) > 20 else { return .ok }
        if abs(dx) > abs(dy) {
            return dx > 0 ? .right : .left
        }
        return dy > 0 ? .down : .up
    }
}

struct NumberPadView: View {
    let onKey: (RemoteCommand) -> Void
    var compact: Bool = false

    private var keySize: CGFloat { compact ? 48 : 54 }

    var body: some View {
        VStack(spacing: compact ? 10 : 12) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: compact ? 12 : 14) {
                    ForEach(1...3, id: \.self) { col in
                        digitKey(row * 3 + col)
                    }
                }
            }
            HStack(spacing: compact ? 12 : 14) {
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
                .font(Theme.ui(compact ? 16 : 18, weight: .semibold))
                .frame(width: keySize, height: keySize)
        }
        .buttonStyle(RemoteTileStyle(circular: true))
    }

    private func textKey(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Theme.ui(10, weight: .semibold))
                .minimumScaleFactor(0.65)
                .frame(width: keySize, height: keySize)
        }
        .buttonStyle(RemoteTileStyle(circular: true))
    }
}

struct PadModeSwitcher: View {
    @Binding var mode: NavPadMode

    var body: some View {
        HStack(spacing: 6) {
            ForEach(NavPadMode.allCases) { item in
                Button {
                    SoundEffects.shared.play(.click)
                    mode = item
                } label: {
                    Image(systemName: item.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(mode == item ? Theme.accent : Theme.textSubtle)
                        .frame(width: 40, height: 28)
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
        .padding(4)
        .background(InsetWell(shape: Capsule(style: .continuous)))
        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: mode)
    }
}
