import Foundation

/// Kitchen basics most people have without thinking of them as bar stock.
/// A chosen staple counts as owned when matching recipes, but is never stored
/// as a `CabinetItem`, so it doesn't appear in the Cabinet and is never
/// suggested by Buy next (see Pantry Staples spec §1).
///
/// Each staple covers catalog styles by name — stable across regenerations of
/// the taxonomy's deterministic ids. Names missing from the loaded catalog are
/// ignored, so a catalog change can't break a saved pantry.
public enum PantryStaple: String, CaseIterable, Sendable, Identifiable {
    case sugar, honey, eggs, sodaWater, lemonsAndLimes, oranges, salt

    public var id: String { rawValue }

    /// Settings toggle title. Kept in core, like `FlavorAxis.settingsTitle`.
    public var displayName: String {
        switch self {
        case .sugar: return "Sugar"
        case .honey: return "Honey"
        case .eggs: return "Eggs"
        case .sodaWater: return "Soda water"
        case .lemonsAndLimes: return "Lemons and limes"
        case .oranges: return "Oranges"
        case .salt: return "Salt"
        }
    }

    /// What the staple stands in for, where its name doesn't already say so.
    public var coverage: String? {
        switch self {
        case .sugar: return "Covers simple and demerara syrup, and sugar rims"
        case .honey: return "Covers honey syrup"
        case .eggs: return "Covers egg white"
        case .lemonsAndLimes: return "Covers fresh juice, wedges and twists"
        case .oranges: return "Covers fresh juice, wheels and twists"
        case .sodaWater, .salt: return nil
        }
    }

    /// Pre-selected on the onboarding pantry step (spec §3, part 2): the three
    /// almost everyone has. The user can untick them or skip the step.
    public static let onboardingDefaults: Set<PantryStaple> = [.sugar, .sodaWater, .lemonsAndLimes]

    /// A one-line "how to make it" tip for a pantry-made style, shown under its
    /// recipe row. `nil` for styles that need no preparation.
    public static func tip(forStyleNamed name: String) -> String? {
        switch name {
        case "Simple Syrup": return "1:1 sugar and hot water, stirred until dissolved."
        case "Demerara Syrup": return "1:1 demerara sugar and hot water, stirred until dissolved."
        case "Honey Syrup": return "1:1 honey and warm water, stirred until smooth."
        default: return nil
        }
    }

    public var styleNames: [String] {
        switch self {
        case .sugar: return ["Simple Syrup", "Demerara Syrup", "Sugar Rim"]
        case .honey: return ["Honey Syrup"]
        case .eggs: return ["Egg White"]
        case .sodaWater: return ["Club Soda"]
        case .lemonsAndLimes: return ["Fresh Lemon", "Fresh Lime", "Lemon Juice", "Lime Juice", "Lemon Twist", "Lime Wedge"]
        case .oranges: return ["Fresh Orange", "Orange Juice", "Orange Wheel", "Orange Twist"]
        case .salt: return ["Kosher Salt Rim"]
        }
    }
}
