import XCTest
@testable import NorseMixologyCore

final class RecipePresentationTests: XCTestCase {
    // MARK: - Fixtures

    private func makeStyle(_ name: String, sweetness: Double = 0.2) -> IngredientStyle {
        IngredientStyle(
            id: UUID(),
            name: name,
            familyId: UUID(),
            categoryId: UUID(),
            exampleBrands: [],
            flavorProfile: FlavorProfile(sweetness: sweetness, bitterness: 0, smokiness: 0, citrus: 0, floral: 0, spice: 0, herbal: 0, fruity: 0, oaky: 0, abv: 40),
            abvMin: 38,
            abvMax: 42
        )
    }

    private func makeIngredient(_ style: IngredientStyle, amount: String = "30ml", isOptional: Bool = false) -> RecipeIngredient {
        RecipeIngredient(ingredientStyleId: style.id, amount: amount, preparation: nil, isOptional: isOptional, substituteNotes: nil)
    }

    private func makeRecipe(name: String = "Test Drink", ingredients: [RecipeIngredient]) -> Recipe {
        Recipe(
            id: UUID(),
            name: name,
            description: "",
            glassType: .coupe,
            method: .shake,
            ingredients: ingredients,
            steps: [],
            flavorProfile: FlavorProfile(sweetness: 0, bitterness: 0, smokiness: 0, citrus: 0, floral: 0, spice: 0, herbal: 0, fruity: 0, oaky: 0, abv: 0),
            tags: [],
            difficulty: .easy,
            imageURL: nil
        )
    }

    private func makeSubstitution(required: IngredientStyle, substitute: IngredientStyle) -> SubstitutionDetail {
        SubstitutionDetail(required: required, substitute: substitute, similarityScore: 0.8, note: "note", ratioHint: nil)
    }

    private func makeResult(
        name: String = "Test Drink",
        matchType: MatchType,
        score: Double? = nil,
        substitutions: [SubstitutionDetail] = [],
        ingredients: [RecipeIngredient] = []
    ) -> RecipeMatchResult {
        RecipeMatchResult(
            recipe: makeRecipe(name: name, ingredients: ingredients),
            matchScore: score ?? (matchType == .exact ? 1.0 : 0.8),
            matchType: matchType,
            substitutions: substitutions
        )
    }

    // MARK: - RecipeStatus

    private func makeEntry(_ result: RecipeMatchResult) -> CatalogEntry {
        CatalogEntry(recipe: result.recipe, match: result, substitutions: result.substitutions, missing: [])
    }

    private func makeEntry(missing: [IngredientStyle]) -> CatalogEntry {
        CatalogEntry(recipe: makeRecipe(ingredients: []), match: nil, substitutions: [], missing: missing)
    }

    func testStatusWords() {
        let campari = makeStyle("Campari"), aperol = makeStyle("Aperol"), gin = makeStyle("Gin")
        let oneSwap = [makeSubstitution(required: campari, substitute: aperol)]
        let twoSwaps = oneSwap + [makeSubstitution(required: gin, substitute: aperol)]

        let ready = RecipeStatus(entry: makeEntry(makeResult(matchType: .exact)))
        XCTAssertEqual(ready.label, "Ready")
        XCTAssertNil(ready.detail)

        let swap = RecipeStatus(entry: makeEntry(makeResult(matchType: .partial, substitutions: oneSwap)))
        XCTAssertEqual(swap.label, "Swap 1")
        XCTAssertEqual(swap.detail, "Aperol for Campari")

        let swaps = RecipeStatus(entry: makeEntry(makeResult(matchType: .partial, substitutions: twoSwaps)))
        XCTAssertEqual(swaps.label, "Swap 2")
        XCTAssertNil(swaps.detail)

        XCTAssertEqual(RecipeStatus(entry: makeEntry(missing: [campari])).label, "Needs Campari")
        XCTAssertEqual(RecipeStatus(entry: makeEntry(missing: [campari, gin])).label, "Needs 2 ingredients")
    }

    /// A user "accept" override resolves at quality 1.0, so the match is exact, but the
    /// substitution is still reported. It must not read as a swap.
    func testExactMatchWithAnAcceptedSubstitutionIsReady() {
        let substitution = makeSubstitution(required: makeStyle("A"), substitute: makeStyle("B"))
        XCTAssertEqual(RecipeStatus(entry: makeEntry(makeResult(matchType: .exact, substitutions: [substitution]))), .ready)
    }

    func testReadySplitsIntoExactAndSwaps() {
        let substitution = makeSubstitution(required: makeStyle("A"), substitute: makeStyle("B"))
        let grouped = GroupedAvailability(entries: [
            makeEntry(makeResult(name: "Swapped", matchType: .partial, substitutions: [substitution])),
            makeEntry(makeResult(name: "Exact", matchType: .exact)),
        ], profile: .neutral)
        XCTAssertEqual(grouped.exact.map(\.recipe.name), ["Exact"])
        XCTAssertEqual(grouped.swaps.map(\.recipe.name), ["Swapped"])
    }

    func testMakeInsteadPrefersSharedIngredientsAndSkipsSwaps() {
        let gin = makeStyle("Gin"), rum = makeStyle("Rum"), campari = makeStyle("Campari")
        let wanted = CatalogEntry(recipe: makeRecipe(ingredients: [makeIngredient(gin), makeIngredient(campari)]),
                                  match: nil, substitutions: [], missing: [campari])
        let rumDrink = makeEntry(makeResult(name: "Rum drink", matchType: .exact, ingredients: [makeIngredient(rum)]))
        let ginDrink = makeEntry(makeResult(name: "Gin drink", matchType: .exact, ingredients: [makeIngredient(gin)]))
        let swapDrink = makeEntry(makeResult(
            name: "Swap", matchType: .partial, substitutions: [makeSubstitution(required: campari, substitute: rum)],
            ingredients: [makeIngredient(gin), makeIngredient(campari)]))

        XCTAssertEqual(MakeInstead.best(for: wanted, among: [rumDrink, swapDrink, ginDrink])?.recipe.name, "Gin drink")
        XCTAssertNil(MakeInstead.best(for: ginDrink, among: [rumDrink]), "nothing to replace when it is already makeable")
    }

    // MARK: - RecipeAvailability

    func testAvailabilityMarksExactSubstitutedAndUnavailableIngredients() {
        let gin = makeStyle("Gin"), vodka = makeStyle("Vodka"), campari = makeStyle("Campari"), orange = makeStyle("Orange Wheel")
        let result = makeResult(
            matchType: .partial,
            substitutions: [makeSubstitution(required: gin, substitute: vodka)],
            ingredients: [
                makeIngredient(gin),
                makeIngredient(campari),
                makeIngredient(orange, isOptional: true),
            ]
        )

        // Cabinet holds the substitute (vodka) and campari, but not the optional orange wheel.
        let rows = RecipeAvailability.rows(for: result, cabinetStyleIds: [vodka.id, campari.id])

        XCTAssertEqual(rows.map(\.status), [.substituted, .exact, .unavailable])
        XCTAssertEqual(rows[0].substitution?.substitute.name, "Vodka")
        XCTAssertNil(rows[1].substitution)
        XCTAssertNil(rows[2].substitution)
    }

    func testAvailabilityPreservesRecipeIngredientOrderAndIdentity() {
        let a = makeStyle("A"), b = makeStyle("B"), c = makeStyle("C")
        let result = makeResult(matchType: .exact, ingredients: [makeIngredient(a), makeIngredient(b), makeIngredient(c)])

        let rows = RecipeAvailability.rows(for: result, cabinetStyleIds: [a.id, b.id, c.id])

        XCTAssertEqual(rows.map(\.ingredient.ingredientStyleId), [a.id, b.id, c.id])
        XCTAssertEqual(Set(rows.map(\.id)).count, 3, "each row needs a distinct id for ForEach")
    }

    func testSubstitutionTakesPrecedenceOverExactStyleInCabinet() {
        // A user "accept" override can substitute even when the exact style is also owned.
        let gin = makeStyle("Gin"), vodka = makeStyle("Vodka")
        let result = makeResult(
            matchType: .exact,
            substitutions: [makeSubstitution(required: gin, substitute: vodka)],
            ingredients: [makeIngredient(gin)]
        )

        let rows = RecipeAvailability.rows(for: result, cabinetStyleIds: [gin.id, vodka.id])

        XCTAssertEqual(rows.first?.status, .substituted)
    }

    // MARK: - Method / difficulty presentation

    func testMethodAndDifficultyDisplayNames() {
        XCTAssertEqual(Method.shake.displayName, "Shake")
        XCTAssertEqual(Method.throwMethod.displayName, "Throw")
        XCTAssertEqual(Difficulty.easy.displayName, "Easy")
        XCTAssertEqual(Difficulty.advanced.displayName, "Advanced")
    }

    // MARK: - Against the real bundled catalog

    private func loadBundledIndexAndRecipes() throws -> (TaxonomyIndex, [Recipe]) {
        let taxonomyURL = try XCTUnwrap(Bundle.module.url(forResource: "taxonomy", withExtension: "json"))
        let recipesURL = try XCTUnwrap(Bundle.module.url(forResource: "recipes", withExtension: "json"))
        let categories = try IngredientTaxonomy.loadCategories(from: Data(contentsOf: taxonomyURL))
        let recipes = try IngredientTaxonomy.loadRecipes(from: Data(contentsOf: recipesURL))
        return (TaxonomyIndex(categories: categories), recipes)
    }

    private func cabinetItem(_ name: String, index: TaxonomyIndex) throws -> CabinetItem {
        let style = try XCTUnwrap(index.stylesById.values.first { $0.name == name })
        return CabinetItem(
            ingredientStyleId: style.id,
            ingredientFamilyId: style.familyId,
            categoryId: style.categoryId,
            displayName: style.name,
            brand: nil,
            style: style.name,
            family: index.familyName(for: style),
            category: index.categoryName(for: style),
            flavorProfile: style.flavorProfile
        )
    }

    func testNegroniCabinetMakesNegroniReadyWithAllRowsExact() throws {
        let (index, recipes) = try loadBundledIndexAndRecipes()
        let cabinet = try ["London Dry Gin", "Bitter Aperitif", "Sweet/Rosso Vermouth"].map { try cabinetItem($0, index: index) }

        let entries = CatalogAvailability.evaluate(recipes: recipes, cabinet: cabinet, index: index)
        let grouped = GroupedAvailability(entries: entries, profile: .neutral)
        let negroni = try XCTUnwrap(grouped.exact.first { $0.recipe.name == "Negroni" })
        XCTAssertEqual(DrinkTint(recipe: negroni.recipe, index: index), .red)

        let rows = RecipeAvailability.rows(for: negroni.recipe, substitutions: negroni.substitutions, cabinetStyleIds: Set(cabinet.map(\.ingredientStyleId)))
        let statusByName = Dictionary(uniqueKeysWithValues: rows.map { (index.stylesById[$0.ingredient.ingredientStyleId]?.name ?? "?", $0.status) })

        XCTAssertEqual(statusByName["London Dry Gin"], .exact)
        XCTAssertEqual(statusByName["Bitter Aperitif"], .exact)
        XCTAssertEqual(statusByName["Sweet/Rosso Vermouth"], .exact)
        // The seed data lists the orange wheel garnish as required, but the engine treats
        // garnishes as skippable — it stays in a perfect match and shows as unavailable.
        XCTAssertEqual(statusByName["Orange Wheel"], .unavailable)
    }

    func testSwappingGinForSameFamilyGinMakesNegroniASwap() throws {
        let (index, recipes) = try loadBundledIndexAndRecipes()
        // Recipe calls for London Dry Gin; the cabinet only has a different gin style.
        let cabinet = try ["Contemporary Gin", "Bitter Aperitif", "Sweet/Rosso Vermouth"].map { try cabinetItem($0, index: index) }

        let entries = CatalogAvailability.evaluate(recipes: recipes, cabinet: cabinet, index: index)
        let grouped = GroupedAvailability(entries: entries, profile: .neutral)
        let negroni = try XCTUnwrap(grouped.swaps.first { $0.recipe.name == "Negroni" })

        let rows = RecipeAvailability.rows(for: negroni.recipe, substitutions: negroni.substitutions, cabinetStyleIds: Set(cabinet.map(\.ingredientStyleId)))
        let substituted = rows.filter { $0.status == .substituted }

        XCTAssertEqual(substituted.count, 1)
        XCTAssertEqual(substituted.first?.substitution?.required.name, "London Dry Gin")
        XCTAssertEqual(substituted.first?.substitution?.substitute.name, "Contemporary Gin")
        XCTAssertEqual(RecipeStatus(entry: negroni).detail, "Contemporary Gin for London Dry Gin")
    }
}
