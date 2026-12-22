import Foundation

// Presentation-facing logic for the Recipe Browser (Phase 4). Kept in the core
// package rather than in views so it can be unit-tested without a simulator and
// so the Android port (Phase 9) can mirror the same rules.

public enum AvailabilityStatus: Equatable, Sendable {
    /// The exact ingredient is in the cabinet.
    case exact
    /// A different ingredient from the cabinet stands in for it.
    case substituted
    /// Not in the cabinet and not substituted. Only optional/garnish
    /// ingredients can end up here — a missing required ingredient drops the
    /// recipe from the results entirely.
    case unavailable
}

/// One recipe ingredient line plus how the user's cabinet covers it.
public struct IngredientAvailability: Equatable, Sendable, Identifiable {
    /// Position in `recipe.ingredients` — unique even if a recipe lists the
    /// same style twice.
    public let id: Int
    public let ingredient: RecipeIngredient
    public let status: AvailabilityStatus
    public let substitution: SubstitutionDetail?
}

public enum RecipeAvailability {
    /// Resolves each ingredient of the matched recipe against the cabinet, in
    /// recipe order. A reported substitution wins over an exact style in the
    /// cabinet, because a user "accept" override can substitute even when the
    /// exact style is also owned.
    public static func rows(for result: RecipeMatchResult, cabinetStyleIds: Set<UUID>) -> [IngredientAvailability] {
        rows(for: result.recipe, substitutions: result.substitutions, cabinetStyleIds: cabinetStyleIds)
    }

    /// For a recipe without a match result — e.g. a favourite the current
    /// cabinet can't make — pass no substitutions: every ingredient is then
    /// simply in the cabinet or not.
    public static func rows(
        for recipe: Recipe,
        substitutions: [SubstitutionDetail],
        cabinetStyleIds: Set<UUID>
    ) -> [IngredientAvailability] {
        let substitutionByRequiredId = Dictionary(
            substitutions.map { ($0.required.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        return recipe.ingredients.enumerated().map { position, ingredient in
            if let substitution = substitutionByRequiredId[ingredient.ingredientStyleId] {
                return IngredientAvailability(id: position, ingredient: ingredient, status: .substituted, substitution: substitution)
            }
            let status: AvailabilityStatus = cabinetStyleIds.contains(ingredient.ingredientStyleId) ? .exact : .unavailable
            return IngredientAvailability(id: position, ingredient: ingredient, status: status, substitution: nil)
        }
    }
}

// MARK: - Display names & symbols

public extension GlassType {
    var displayName: String {
        switch self {
        case .coupe: return "Coupe"
        case .rocks: return "Rocks"
        case .highball: return "Highball"
        case .martini: return "Martini"
        case .collins: return "Collins"
        case .hurricane: return "Hurricane"
        case .flute: return "Flute"
        case .mug: return "Mug"
        case .wineGlass: return "Wine glass"
        }
    }
}

public extension Method {
    var displayName: String {
        switch self {
        case .shake: return "Shake"
        case .stir: return "Stir"
        case .build: return "Build"
        case .blend: return "Blend"
        case .throwMethod: return "Throw"
        }
    }

    /// How the drink was made, for a recipe's one-line description.
    var pastTense: String {
        switch self {
        case .shake: return "Shaken"
        case .stir: return "Stirred"
        case .build: return "Built"
        case .blend: return "Blended"
        case .throwMethod: return "Thrown"
        }
    }
}

public extension Difficulty {
    var displayName: String {
        switch self {
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .advanced: return "Advanced"
        }
    }
}
