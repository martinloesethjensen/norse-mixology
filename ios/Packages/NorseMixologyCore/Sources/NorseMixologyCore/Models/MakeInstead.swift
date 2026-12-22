import Foundation

/// "Make instead, right now": the closest drink the cabinet makes exactly,
/// offered on a recipe that is still missing something.
public enum MakeInstead {
    /// How much each shared required ingredient adds to the flavour similarity (0…1).
    private static let sharedIngredientWeight = 0.15

    public static func best(for entry: CatalogEntry, among ready: [CatalogEntry]) -> CatalogEntry? {
        guard entry.match == nil else { return nil }
        let wanted = requiredStyleIds(entry.recipe)
        func score(_ candidate: CatalogEntry) -> Double {
            let shared = wanted.intersection(requiredStyleIds(candidate.recipe)).count
            return FlavorSimilarity.cosine(entry.recipe.flavorProfile, candidate.recipe.flavorProfile)
                + Double(shared) * sharedIngredientWeight
        }
        var best: (entry: CatalogEntry, score: Double)?
        for candidate in ready where candidate.id != entry.id && RecipeStatus(entry: candidate) == .ready {
            let value = score(candidate)
            if value > (best?.score ?? -1) { best = (candidate, value) }
        }
        return best?.entry
    }

    private static func requiredStyleIds(_ recipe: Recipe) -> Set<UUID> {
        Set(recipe.ingredients.filter { !$0.isOptional }.map(\.ingredientStyleId))
    }
}
