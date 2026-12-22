import SwiftUI
import UIKit
import NorseMixologyCore

/// "Ember Hall" tokens: warm charcoal, brass and bone, with oxblood for heroes
/// (see NORSE_MIXOLOGY_BUILD.md → Design System). The values live in
/// `EmberPalette` (core), where their contrast is unit-tested.
///
/// Every screen takes its colours, radii and text styles from here — nothing
/// else in the app hard-codes a colour or a font size.
enum DesignTokens {
    static let background = Color.adaptive(EmberPalette.background)
    /// Cards. They lift by colour alone: no borders, no shadows.
    static let surface = Color.adaptive(EmberPalette.surface)
    /// Tiles and insets on a card.
    static let surfaceRaised = Color.adaptive(EmberPalette.surfaceRaised)
    static let border = Color.adaptive(EmberPalette.border)
    /// Brass in dark, oxblood in light. For actions, never for status.
    static let accent = Color.adaptive(EmberPalette.accent)
    /// Text on accent fills (the primary button).
    static let onAccent = Color.adaptive(EmberPalette.onAccent)
    static let textPrimary = Color.adaptive(EmberPalette.textPrimary)
    static let textSecondary = Color.adaptive(EmberPalette.textSecondary)

    static let hero = Color.adaptive(EmberPalette.hero)
    static let onHero = Color.adaptive(EmberPalette.onHero)
    static let onHeroSecondary = Color.adaptive(EmberPalette.onHeroSecondary)
    static let heroLine = Color.adaptive(EmberPalette.heroLine)

    static let ready = Color.adaptive(EmberPalette.ready)
    static let swap = Color.adaptive(EmberPalette.swap)
    static let missing = Color.adaptive(EmberPalette.missing)
    static let readyTint = Color.adaptive(EmberPalette.readyTint)
    static let swapTint = Color.adaptive(EmberPalette.swapTint)
    static let missingTint = Color.adaptive(EmberPalette.missingTint)
    static let runningLow = Color.adaptive(EmberPalette.runningLow)

    enum Radius {
        static let small: CGFloat = 10
        static let medium: CGFloat = 14
        static let large: CGFloat = 24
    }

    /// The margin on both sides of every screen.
    static let gutter: CGFloat = 20
}

extension Color {
    /// A palette colour that resolves to its dark or light value following
    /// the system appearance.
    static func adaptive(_ color: PaletteColor) -> Color {
        Color(uiColor: .adaptive(color))
    }

    /// A drink colour (`DrinkTint`), the same in both appearances.
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }
}

private extension UIColor {
    static func adaptive(_ color: PaletteColor) -> UIColor {
        UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? color.dark : color.light)
        }
    }

    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Typography

/// The Design System's text roles. Fraunces is for recipe names and screen
/// heroes only; everything else is SF Pro. All scale with Dynamic Type.
enum DSTextStyle {
    case count      // Fraunces 64 — the number on Tonight
    case hero       // Fraunces 38 — the name on a recipe's own screen
    case display    // Fraunces 34 — screen heroes
    case title      // Fraunces 21 — recipe names on cards
    case tileTitle  // Fraunces 18 — recipe names on small tiles
    case heading    // SF 17 semibold
    case body       // SF 15
    case caption    // SF 13
    case overline   // SF 11 bold, uppercase and spaced — section labels

    fileprivate var baseSize: CGFloat {
        switch self {
        case .count: return 64
        case .hero: return 38
        case .display: return 34
        case .title: return 21
        case .tileTitle: return 18
        case .heading: return 17
        case .body: return 15
        case .caption: return 13
        case .overline: return 11
        }
    }

    fileprivate var relativeTo: Font.TextStyle {
        switch self {
        case .count, .hero, .display: return .largeTitle
        case .title: return .title3
        case .tileTitle, .heading: return .headline
        case .body: return .subheadline
        case .caption: return .footnote
        case .overline: return .caption2
        }
    }

    fileprivate func font(size: CGFloat) -> Font {
        switch self {
        case .count, .hero, .display: return .custom(DSFont.serifSemiBold, fixedSize: size)
        case .title, .tileTitle: return .custom(DSFont.serifMedium, fixedSize: size)
        case .heading: return .system(size: size, weight: .semibold)
        case .body, .caption: return .system(size: size)
        case .overline: return .system(size: size, weight: .bold)
        }
    }
}

/// Fraunces (OFL, see Fonts/OFL.txt), registered in Info.plist's UIAppFonts.
enum DSFont {
    static let serifSemiBold = "Fraunces-SemiBold"
    static let serifMedium = "Fraunces-Medium"

    /// Large navigation titles ("Recipes", "Cabinet") in the display serif. Call once, before any screen exists.
    @MainActor
    static func styleNavigationTitles() {
        guard let font = UIFont(name: serifSemiBold, size: 34) else { return }
        UINavigationBar.appearance().largeTitleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: font)
        ]
    }
}

private struct DSTextModifier: ViewModifier {
    let style: DSTextStyle
    @ScaledMetric private var size: CGFloat

    init(style: DSTextStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.baseSize, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content
            .font(style.font(size: size))
            .tracking(style == .overline ? 1.4 : 0)
            .textCase(style == .overline ? .uppercase : nil)
    }
}

extension View {
    func dsText(_ style: DSTextStyle) -> some View {
        modifier(DSTextModifier(style: style))
    }
}

// MARK: - Status colours

extension RecipeStatus {
    var color: Color {
        switch self {
        case .ready: return DesignTokens.ready
        case .swap: return DesignTokens.swap
        case .needs: return DesignTokens.missing
        }
    }

    var tint: Color {
        switch self {
        case .ready: return DesignTokens.readyTint
        case .swap: return DesignTokens.swapTint
        case .needs: return DesignTokens.missingTint
        }
    }

    /// Missing is a ring, so the three never differ by colour alone.
    var isHollow: Bool {
        if case .needs = self { return true }
        return false
    }
}

// MARK: - Shared screen styling

extension View {
    /// The Design System Background token behind a screen's content.
    func dsScreenBackground() -> some View {
        background(DesignTokens.background)
    }

    /// For `List` / `Form`: hides the system grouped background so the
    /// Background token shows through.
    func dsListBackground() -> some View {
        scrollContentBackground(.hidden).background(DesignTokens.background)
    }

    /// A flat card: surface colour, no border.
    func dsCard(padding: CGFloat = 16, radius: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(DesignTokens.surface))
    }

    /// Briefly shows `text` as a banner above the bottom edge each time
    /// `trigger` changes (increment it to show), and announces it to VoiceOver.
    func transientNotice(_ text: String, trigger: Int) -> some View {
        modifier(TransientNoticeModifier(text: text, trigger: trigger))
    }
}

private struct TransientNoticeModifier: ViewModifier {
    let text: String
    let trigger: Int
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if isVisible {
                    Text(text)
                        .dsText(.heading)
                        .foregroundStyle(DesignTokens.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(DesignTokens.surfaceRaised))
                        .overlay(Capsule().strokeBorder(DesignTokens.border, lineWidth: 1))
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            // Each new trigger cancels the previous task, restarting the timer.
            .task(id: trigger) {
                guard trigger > 0 else { return }
                withAnimation(.easeInOut(duration: 0.2)) { isVisible = true }
                AccessibilityNotification.Announcement(text).post()
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.2)) { isVisible = false }
            }
    }
}

/// The primary call-to-action: filled accent (brass / oxblood), 50 pt tall.
struct DSPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .dsText(.heading)
            .multilineTextAlignment(.center)
            .foregroundStyle(DesignTokens.onAccent)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.medium, style: .continuous)
                    .fill(DesignTokens.accent.opacity(configuration.isPressed ? 0.8 : 1))
            )
            .opacity(isEnabled ? 1 : 0.5)
    }
}

/// The quieter action beside or instead of a primary one: a hairline outline.
struct DSOutlineButtonStyle: ButtonStyle {
    var minHeight: CGFloat = 46
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .dsText(.body)
            .fontWeight(.semibold)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? DesignTokens.textPrimary : DesignTokens.textSecondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(configuration.isPressed ? DesignTokens.surfaceRaised : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(DesignTokens.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == DSPrimaryButtonStyle {
    static var dsPrimary: DSPrimaryButtonStyle { DSPrimaryButtonStyle() }
}

extension ButtonStyle where Self == DSOutlineButtonStyle {
    static var dsOutline: DSOutlineButtonStyle { DSOutlineButtonStyle() }
}
