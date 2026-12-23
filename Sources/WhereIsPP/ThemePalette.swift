import AppKit
import SwiftUI
import WhereIsPPCore

struct ThemePalette {
    let theme: AppTheme
    let colorScheme: ColorScheme?
    let cornerRadius: CGFloat
    let rowCornerRadius: CGFloat
    let fontDesign: Font.Design
    let usesMonospaceInput: Bool
    let showsBlueprintGrid: Bool

    let backgroundOverlay: Color
    let borderColor: Color
    let dividerColor: Color
    let footerBackground: Color

    let primaryText: Color
    let secondaryText: Color
    let tertiaryText: Color

    let accent: Color
    let calculatorAccent: Color
    let aiAccent: Color
    let errorColor: Color

    let selectionFill: Color
    let selectionBorder: Color
    let pillBackground: Color
    let userBubbleFill: Color
    let assistantBubbleFill: Color

    let inputTextNSColor: NSColor
    let inputPlaceholderNSColor: NSColor
    let inputCursorNSColor: NSColor

    let swatches: [Color]

    static func palette(for theme: AppTheme) -> ThemePalette {
        switch theme {
        case .nativeGlass:
            return ThemePalette(
                theme: .nativeGlass,
                colorScheme: nil,
                cornerRadius: 16,
                rowCornerRadius: 9,
                fontDesign: .default,
                usesMonospaceInput: false,
                showsBlueprintGrid: false,
                backgroundOverlay: .clear,
                borderColor: Color.primary.opacity(0.14),
                dividerColor: Color.primary.opacity(0.14),
                footerBackground: Color.primary.opacity(0.03),
                primaryText: .primary,
                secondaryText: .secondary,
                tertiaryText: Color.secondary.opacity(0.65),
                accent: .accentColor,
                calculatorAccent: .accentColor,
                aiAccent: .accentColor,
                errorColor: .red,
                selectionFill: Color.accentColor.opacity(0.22),
                selectionBorder: .clear,
                pillBackground: Color.primary.opacity(0.08),
                userBubbleFill: Color.primary.opacity(0.06),
                assistantBubbleFill: Color.accentColor.opacity(0.09),
                inputTextNSColor: .labelColor,
                inputPlaceholderNSColor: .placeholderTextColor,
                inputCursorNSColor: .controlAccentColor,
                swatches: [
                    Color(nsColor: .windowBackgroundColor),
                    .accentColor,
                    Color.primary.opacity(0.5)
                ]
            )

        case .p2sk8Cobalt:
            // Matched to P2SK8 cobalt-blueprint wallpaper with hot magenta & skateboard coral accents
            let deepCobalt = Color(hex: 0x091145)
            let footerCobalt = Color(hex: 0x060B2E)
            let gridBlue = Color(hex: 0x3D63FF)
            let stickerWhite = Color(hex: 0xF5F7FF)
            let periwinkle = Color(hex: 0x9BB2FF)
            let blueprintMuted = Color(hex: 0x5B73BA)
            let hotMagenta = Color(hex: 0xF03E72)
            let skateCoral = Color(hex: 0xFF7452)
            let skyGlow = Color(hex: 0x6AA8FF)
            let errRed = Color(hex: 0xFF6B8B)

            return ThemePalette(
                theme: .p2sk8Cobalt,
                colorScheme: .dark,
                cornerRadius: 15,
                rowCornerRadius: 9,
                fontDesign: .rounded,
                usesMonospaceInput: false,
                showsBlueprintGrid: true,
                backgroundOverlay: deepCobalt.opacity(0.86),
                borderColor: gridBlue.opacity(0.55),
                dividerColor: gridBlue.opacity(0.24),
                footerBackground: footerCobalt.opacity(0.82),
                primaryText: stickerWhite,
                secondaryText: periwinkle,
                tertiaryText: blueprintMuted,
                accent: hotMagenta,
                calculatorAccent: skateCoral,
                aiAccent: skyGlow,
                errorColor: errRed,
                selectionFill: hotMagenta.opacity(0.22),
                selectionBorder: hotMagenta.opacity(0.55),
                pillBackground: gridBlue.opacity(0.20),
                userBubbleFill: gridBlue.opacity(0.18),
                assistantBubbleFill: hotMagenta.opacity(0.14),
                inputTextNSColor: NSColor(hex: 0xF5F7FF),
                inputPlaceholderNSColor: NSColor(hex: 0x6982CC),
                inputCursorNSColor: NSColor(hex: 0xF03E72),
                swatches: [deepCobalt, hotMagenta, skateCoral, stickerWhite]
            )

        case .catppuccinMocha:
            // Official Catppuccin Mocha palette
            let base = Color(hex: 0x1E1E2E)
            let mantle = Color(hex: 0x181825)
            let surface0 = Color(hex: 0x313244)
            let text = Color(hex: 0xCDD6F4)
            let subtext0 = Color(hex: 0xA6ADC8)
            let overlay0 = Color(hex: 0x6C7086)
            let lavender = Color(hex: 0xB4BEFE)
            let mauve = Color(hex: 0xCBA6F7)
            let peach = Color(hex: 0xFAB387)
            let red = Color(hex: 0xF38BA8)

            return ThemePalette(
                theme: .catppuccinMocha,
                colorScheme: .dark,
                cornerRadius: 16,
                rowCornerRadius: 10,
                fontDesign: .rounded,
                usesMonospaceInput: false,
                showsBlueprintGrid: false,
                backgroundOverlay: base.opacity(0.88),
                borderColor: lavender.opacity(0.28),
                dividerColor: surface0.opacity(0.9),
                footerBackground: mantle.opacity(0.75),
                primaryText: text,
                secondaryText: subtext0,
                tertiaryText: overlay0,
                accent: lavender,
                calculatorAccent: peach,
                aiAccent: mauve,
                errorColor: red,
                selectionFill: lavender.opacity(0.18),
                selectionBorder: lavender.opacity(0.32),
                pillBackground: surface0.opacity(0.9),
                userBubbleFill: surface0.opacity(0.65),
                assistantBubbleFill: mauve.opacity(0.13),
                inputTextNSColor: NSColor(hex: 0xCDD6F4),
                inputPlaceholderNSColor: NSColor(hex: 0x6C7086),
                inputCursorNSColor: NSColor(hex: 0xB4BEFE),
                swatches: [base, lavender, mauve, peach]
            )

        case .retroTerminal:
            let bg = Color(hex: 0x070C09)
            let footerBg = Color(hex: 0x040806)
            let phosphor = Color(hex: 0x33FF88)
            let dimGreen = Color(hex: 0x6DB88B)
            let mutedGreen = Color(hex: 0x3A6E4E)
            let amber = Color(hex: 0xFFB84D)
            let errRed = Color(hex: 0xFF5C5C)

            return ThemePalette(
                theme: .retroTerminal,
                colorScheme: .dark,
                cornerRadius: 10,
                rowCornerRadius: 6,
                fontDesign: .monospaced,
                usesMonospaceInput: true,
                showsBlueprintGrid: false,
                backgroundOverlay: bg.opacity(0.93),
                borderColor: phosphor.opacity(0.38),
                dividerColor: phosphor.opacity(0.20),
                footerBackground: footerBg.opacity(0.90),
                primaryText: phosphor,
                secondaryText: dimGreen,
                tertiaryText: mutedGreen,
                accent: phosphor,
                calculatorAccent: amber,
                aiAccent: phosphor,
                errorColor: errRed,
                selectionFill: phosphor.opacity(0.15),
                selectionBorder: phosphor.opacity(0.45),
                pillBackground: phosphor.opacity(0.12),
                userBubbleFill: phosphor.opacity(0.08),
                assistantBubbleFill: phosphor.opacity(0.14),
                inputTextNSColor: NSColor(hex: 0x33FF88),
                inputPlaceholderNSColor: NSColor(hex: 0x3A6E4E),
                inputCursorNSColor: NSColor(hex: 0x33FF88),
                swatches: [bg, phosphor, amber, Color(hex: 0x163824)]
            )
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

private extension NSColor {
    convenience init(hex: UInt32) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}
