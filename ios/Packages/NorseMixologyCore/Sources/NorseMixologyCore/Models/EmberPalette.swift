import Foundation

/// One design-system colour as 0xRRGGBB, resolved per system appearance.
public struct PaletteColor: Equatable, Sendable {
    public let dark: UInt32
    public let light: UInt32

    public init(dark: UInt32, light: UInt32) {
        self.dark = dark
        self.light = light
    }

    /// A colour that is the same in both appearances.
    public init(_ both: UInt32) {
        self.init(dark: both, light: both)
    }
}

/// The "Ember Hall" design system's colour values: warm charcoal, brass and
/// bone, with oxblood kept for heroes (see NORSE_MIXOLOGY_BUILD.md → Design
/// System). Kept free of UIKit so the contrast floor is unit-tested here; the
/// app's `DesignTokens` maps these to SwiftUI colours, and nothing else
/// defines a colour (drink colours live in `DrinkTint`).
public enum EmberPalette {
    public static let background = PaletteColor(dark: 0x14110F, light: 0xF7F1E6)
    public static let surface = PaletteColor(dark: 0x1F1A17, light: 0xFFFDF8)
    public static let surfaceRaised = PaletteColor(dark: 0x2B2420, light: 0xEFE6D7)
    public static let border = PaletteColor(dark: 0x3A322C, light: 0xE3D8C6)
    public static let textPrimary = PaletteColor(dark: 0xF2E8D8, light: 0x1C1714)
    public static let textSecondary = PaletteColor(dark: 0xA89A8A, light: 0x6B5E53)
    /// Brass in dark, oxblood in light. For actions, never for status.
    public static let accent = PaletteColor(dark: 0xD4AF6A, light: 0x7A2630)
    /// Text on accent fills (primary buttons).
    public static let onAccent = PaletteColor(dark: 0x2A1E08, light: 0xF7F1E6)

    /// The Tonight hero. The same in both appearances.
    public static let hero = PaletteColor(0x7A2630)
    public static let onHero = PaletteColor(0xF2E8D8)
    public static let onHeroSecondary = PaletteColor(0xF2D9CF)

    /// Glass outlines and the heart on a hero.
    public static let heroLine = PaletteColor(0xE6C98F)

    // Status: sage = ready, frost = works with a swap, ash = needs something.
    // The light values are darker than the style board's (#3E7A36, #2F6A9E, #7D6F63),
    // which fell below 4.5:1, or close to it, as text on Surface Raised.
    public static let ready = PaletteColor(dark: 0x8DBF7F, light: 0x37702F)
    public static let swap = PaletteColor(dark: 0x8FB4D9, light: 0x2B6294)
    public static let missing = PaletteColor(dark: 0xB5A797, light: 0x6F6257)
    // Backgrounds of the recipe screen's status card.
    public static let readyTint = PaletteColor(dark: 0x1D2619, light: 0xE6EFDF)
    public static let swapTint = PaletteColor(dark: 0x1B232B, light: 0xE1EBF4)
    public static let missingTint = PaletteColor(dark: 0x221D19, light: 0xEFE6D7)

    /// The "running low" dot on a shelf tile.
    public static let runningLow = PaletteColor(dark: 0xE0A458, light: 0xB06A12)

    // App icon and launch artwork (ios/design/*.svg use the same values).
    public static let iconOxblood: UInt32 = 0x4A1D22
    public static let iconBrass: UInt32 = 0xD2AE6A
    public static let iconLiquid: UInt32 = 0x8E3A3F
}

/// WCAG 2.x colour maths for 0xRRGGBB values.
public enum WCAG {
    public static func contrastRatio(_ a: UInt32, _ b: UInt32) -> Double {
        let la = relativeLuminance(a)
        let lb = relativeLuminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// HSL hue in 0..<360.
    public static func hueDegrees(_ c: UInt32) -> Double {
        let (r, g, b) = channels(c)
        let maxC = max(r, g, b)
        let delta = maxC - min(r, g, b)
        guard delta > 0 else { return 0 }
        let hue: Double
        if maxC == r {
            hue = 60 * ((g - b) / delta).truncatingRemainder(dividingBy: 6)
        } else if maxC == g {
            hue = 60 * ((b - r) / delta + 2)
        } else {
            hue = 60 * ((r - g) / delta + 4)
        }
        return hue < 0 ? hue + 360 : hue
    }

    private static func channels(_ c: UInt32) -> (Double, Double, Double) {
        (Double((c >> 16) & 0xFF) / 255, Double((c >> 8) & 0xFF) / 255, Double(c & 0xFF) / 255)
    }

    private static func relativeLuminance(_ c: UInt32) -> Double {
        func linear(_ v: Double) -> Double {
            v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        let (r, g, b) = channels(c)
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
}
