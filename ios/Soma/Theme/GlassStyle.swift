import SwiftUI

/// Flat light canvas.
struct MinimalPanelBackground: View {
    var body: some View {
        Theme.canvas.ignoresSafeArea()
    }
}

/// Soft light canvas for the app shell.
struct AmbientBackground: View {
    var body: some View {
        Theme.canvas.ignoresSafeArea()
    }
}

/// Button tints for the soft-UI keys. Most keys share the same light face and
/// differ only in icon color; `accent` is a filled violet key.
enum RemoteButtonTint {
    case neutral, accent, success, danger, power

    func faceColors(pressed: Bool) -> [Color] {
        switch self {
        case .accent:
            return pressed
                ? [Theme.buttonFillPressed, Theme.buttonFillPressed]
                : [Theme.accentBright, Theme.accent]
        default:
            return pressed
                ? [Theme.facePressedTop, Theme.facePressedBottom]
                : [Theme.faceTop, Theme.faceBottom]
        }
    }

    var labelColor: Color {
        switch self {
        case .neutral: return Theme.textPrimary
        case .accent:  return .white
        case .success: return Theme.success
        case .danger:  return Theme.error
        case .power:   return Theme.power
        }
    }
}

/// Raised soft-UI key cap: light face with a dual drop shadow
/// (dark bottom-trailing, light top-leading). Pressing sinks the key —
/// shadows collapse and the face gradient inverts.
struct GlassButtonBackground: View {
    var cornerRadius: CGFloat = Theme.radiusButton
    var tint: RemoteButtonTint = .neutral
    var circular: Bool = false
    var pressed: Bool = false

    var body: some View {
        Group {
            if circular {
                face(Circle())
            } else {
                face(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        }
    }

    private func face<S: InsettableShape>(_ shape: S) -> some View {
        shape
            .fill(
                LinearGradient(
                    colors: tint.faceColors(pressed: pressed),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(pressed ? 0.35 : 0.90),
                            Color.white.opacity(0.05),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .softShadow(pressed: pressed)
    }
}

extension View {
    /// Dual neumorphic drop shadow. Collapses when pressed.
    func softShadow(pressed: Bool = false) -> some View {
        self
            .shadow(color: Theme.shadowDark.opacity(pressed ? 0.25 : 1),
                    radius: pressed ? 2 : Theme.shadowRadius,
                    x: pressed ? 1 : Theme.shadowOffset,
                    y: pressed ? 1 : Theme.shadowOffset)
            .shadow(color: Theme.shadowLight.opacity(pressed ? 0.4 : 1),
                    radius: pressed ? 2 : Theme.shadowRadius,
                    x: pressed ? -1 : -Theme.shadowOffset,
                    y: pressed ? -1 : -Theme.shadowOffset)
    }
}

/// A sunken well — used for switcher tracks and input fields.
struct InsetWell<S: InsettableShape>: View {
    let shape: S

    var body: some View {
        shape
            .fill(Theme.surfaceDeep)
            .overlay(
                shape.strokeBorder(Theme.shadowDark.opacity(0.35), lineWidth: 1)
                    .blur(radius: 1)
            )
            .overlay(
                shape.strokeBorder(Color.white.opacity(0.7), lineWidth: 1)
                    .offset(y: 1)
                    .mask(shape.fill(LinearGradient(colors: [.clear, .black],
                                                    startPoint: .top,
                                                    endPoint: .bottom)))
            )
    }
}

struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = Theme.radiusCard
    var highlighted: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                    )
                    .softShadow()
            )
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = Theme.radiusCard,
                   highlighted: Bool = false) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius, highlighted: highlighted))
    }

    func glassField() -> some View {
        textFieldStyle(.plain)
            .foregroundColor(Theme.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                InsetWell(shape: RoundedRectangle(cornerRadius: Theme.radiusInput,
                                                  style: .continuous))
            )
    }
}

/// Minimal section — label + content.
struct SectionCard<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(Theme.caption(11, weight: .semibold))
                    .foregroundColor(Theme.textMuted)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LiveDot: View {
    var color: Color = Theme.success

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
    }
}
