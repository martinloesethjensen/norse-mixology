import Foundation
import NorseMixologyCore

/// Every recipe evaluated against the current cabinet and pantry. Shared
/// app-wide, so Tonight, Recipes, Cabinet and Saved always agree.
///
/// Evaluating the ~180 bundled recipes is near-instant, so `refresh` is
/// synchronous and there is no loading state (see Phase 3 notes).
@Observable
final class RecipeBrowserViewModel {
    /// Every catalog recipe, as of the last refresh.
    private(set) var entries: [CatalogEntry] = []
    private(set) var availability = GroupedAvailability.empty
    /// Styles that count as owned: the cabinet plus the pantry.
    private(set) var cabinetStyleIds: Set<UUID> = []
    private(set) var filterOptions = RecipeFilterOptions.empty
    /// For filter chip labels (base spirit family names).
    private(set) var familyNamesById: [UUID: String] = [:]
    /// The user's taste as of the last refresh.
    private(set) var tasteProfile = UserTasteProfile.neutral

    /// Ready | Close | All, plus the search text and filters they share.
    var browseState = RecipeBrowseState()
    /// The "For my taste" chip: only recipes that lean the user's way.
    var tasteOnly = false
    /// The user's ratings (recipe id → 0.5…5), kept in sync by the Recipes tab; the "My ratings" filter reads them.
    var ratings: [UUID: Double] = [:]

    /// Recipe scores are blends, so flavour words are read against the catalog's own extremes.
    private var flavorScale = RecipeFlavorScale(recipes: [])
    private var tints: [UUID: DrinkTint] = [:]
    private var entriesById: [UUID: CatalogEntry] = [:]
    /// Replaced on every refresh together with `entries`, which is observed.
    @ObservationIgnored private var index = TaxonomyIndex(categories: [])

    var hasTaste: Bool { TasteRanking.isActive(tasteProfile) }
    var isFiltering: Bool { !browseState.filter.isEmpty || tasteOnly }

    /// The catalog with the current search and filters applied.
    var visible: GroupedAvailability {
        let filtered = availability.filtered(by: browseState.filter, index: index, ratings: ratings)
        guard tasteOnly, hasTaste else { return filtered }
        return filtered.filtered { suitsTaste($0.recipe) }
    }

    func entry(for id: UUID) -> CatalogEntry? { entriesById[id] }

    func tint(for recipe: Recipe) -> DrinkTint { tints[recipe.id] ?? .clear }

    func clearFilters() {
        browseState.filter.clear()
        tasteOnly = false
    }

    // MARK: - Words

    /// "Bitter · Herbal": up to two flavours that stand out.
    func flavorWords(for recipe: Recipe, limit: Int = 2) -> [String] {
        FlavorNotes.notes(for: flavorScale.relative(recipe.flavorProfile), limit: limit).map(\.axis.displayName)
    }

    /// "Bitter · Herbal · Stirred · Easy"
    func flavorLine(for recipe: Recipe) -> String {
        (flavorWords(for: recipe) + [recipe.method.pastTense, recipe.difficulty.displayName]).joined(separator: " · ")
    }

    /// Has a flavour the user leans toward, or none they lean away from when they only have dislikes.
    private func suitsTaste(_ recipe: Recipe) -> Bool {
        let axes = FlavorNotes.notes(for: flavorScale.relative(recipe.flavorProfile), limit: FlavorAxis.allCases.count).map(\.axis)
        let leans = axes.map { TasteFit.lean(of: tasteProfile, on: $0) }
        guard !leans.contains(.away) else { return false }
        return leans.contains(.toward) || TasteFit.axesLeaningToward(tasteProfile).isEmpty
    }

    // MARK: - Shopping

    /// The bottles worth buying next, leaving out what is already on the list.
    func buyNext(listedStyleIds: Set<UUID>, limit: Int) -> [BuyNextSuggestion] {
        BuyNextRanking.rank(entries: entries, listedStyleIds: listedStyleIds, profile: tasteProfile, limit: limit)
    }

    // MARK: - Refresh

    /// Re-evaluates the catalog. Pantry staples count as owned for every result, but never enter SwiftData.
    func refresh(cabinet ownedItems: [CabinetItem], taxonomyStore: TaxonomyStore) {
        let index = taxonomyStore.index
        let recipes = taxonomyStore.recipes
        let cabinet = Pantry.effectiveCabinet(ownedItems, staples: PantryStore.load(), index: index)
        let profile = TasteProfileStore.load()

        self.index = index
        tasteProfile = profile
        if !TasteRanking.isActive(profile) { tasteOnly = false }
        cabinetStyleIds = Set(cabinet.map(\.ingredientStyleId))
        familyNamesById = taxonomyStore.familyNamesById
        // The catalog is loaded once per launch, so what depends only on it is worked out once.
        if tints.count != recipes.count {
            flavorScale = RecipeFlavorScale(recipes: recipes)
            filterOptions = RecipeFilterOptions(recipes: recipes, index: index)
            tints = Dictionary(recipes.map { ($0.id, DrinkTint(recipe: $0, index: index)) }, uniquingKeysWith: { first, _ in first })
        }
        entries = CatalogAvailability.evaluate(recipes: recipes, cabinet: cabinet, index: index)
        entriesById = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        availability = GroupedAvailability(entries: entries, profile: profile)
    }
}
