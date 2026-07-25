import SwiftUI

extension Color {
    /// Builds a color from a 0xRRGGBB hex value.
    init(hex: UInt, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// Design tokens — light neumorphic (soft UI) with a violet accent.
enum Theme {

    // MARK: Canvas & surfaces
    static let canvas      = Color(hex: 0xE8EBF2)
    static let surfaceBase = Color(hex: 0xEEF1F7)
    static let surfaceDeep = Color(hex: 0xDCE0EA)

    /// Raised key-cap face gradient (top-leading light → bottom-trailing dark).
    static let faceTop    = Color(hex: 0xF6F8FC)
    static let faceBottom = Color(hex: 0xE3E7F0)
    /// Pressed (sunken) face gradient.
    static let facePressedTop    = Color(hex: 0xDEE2EC)
    static let facePressedBottom = Color(hex: 0xEBEEF5)

    static let glassFill  = Color.white.opacity(0.55)
    static let glassHover = Color.white.opacity(0.75)
    static let border       = Color.white.opacity(0.80)
    static let borderStrong = Color.white.opacity(0.95)

    // MARK: Neumorphic shadows
    static let shadowDark  = Color(hex: 0xA6AEC5, alpha: 0.55)
    static let shadowLight = Color.white.opacity(0.95)

    // MARK: Text
    static let textPrimary = Color(hex: 0x3C4257)
    static let textMuted   = Color(hex: 0x8A90A6)
    static let textSubtle  = Color(hex: 0xB0B6C8)

    // MARK: Accent — soft violet
    static let accent       = Color(hex: 0x6C5CE7)
    static let accentBright = Color(hex: 0x7C6BFF)
    static let accentHover  = Color(hex: 0x8A7BFF)
    static let accentSoft   = Color(hex: 0x6C5CE7, alpha: 0.14)
    static let accentGlow   = Color(hex: 0x6C5CE7, alpha: 0.35)

    /// Flat fills for accent buttons.
    static let buttonFill        = Color(hex: 0x6C5CE7)
    static let buttonFillPressed = Color(hex: 0x5B4CD1)
    static let buttonBorder      = Color.white.opacity(0.85)

    // MARK: Semantic
    static let link    = Color(hex: 0x6C5CE7)
    static let success = Color(hex: 0x27B96C)
    static let error   = Color(hex: 0xE85347)
    static let warning = Color(hex: 0xF5A623)
    static let info    = Color(hex: 0x3EA8F0)
    /// Power key icon — warm coral red, like classic remotes.
    static let power   = Color(hex: 0xE85347)

    // MARK: Layout
    static let columnWidth: CGFloat = 252
    static let wideColumnWidth: CGFloat = 340
    static let railWidth:   CGFloat = 52
    static let contentPaddingH: CGFloat = 12
    static var contentPaneWidth: CGFloat { columnWidth + contentPaddingH * 2 }
    static var wideContentPaneWidth: CGFloat { wideColumnWidth + contentPaddingH * 2 }
    static var windowWidth: CGFloat { railWidth + contentPaneWidth }
    static var wideWindowWidth: CGFloat { railWidth + wideContentPaneWidth }

    // MARK: Radii
    static let radiusControl: CGFloat = 8
    static let radiusButton:  CGFloat = 18
    static let radiusInput:   CGFloat = 14
    static let radiusCard:    CGFloat = 22
    static let radiusHero:    CGFloat = 28

    // MARK: Button surfaces
    static let buttonSurface        = Color.white.opacity(0.45)
    static let buttonSurfacePressed = Color.white.opacity(0.25)

    // MARK: Soft shadow metrics
    static let shadowRadius: CGFloat = 9
    static let shadowOffset: CGFloat = 6

    // MARK: Fonts
    // SF Pro (system default) for a neutral remote-control feel. Monospaced only
    // for technical values like IPs, timers and channel entry.

    /// Primary UI type: buttons, labels, headings.
    static func ui(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func heading(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        ui(size, weight: weight)
    }

    /// Secondary captions and helper text.
    static func caption(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        ui(size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}
