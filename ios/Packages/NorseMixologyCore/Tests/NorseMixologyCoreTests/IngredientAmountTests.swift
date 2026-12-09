import XCTest
@testable import NorseMixologyCore

final class IngredientAmountTests: XCTestCase {
    private func line(_ amount: String, _ quantity: Double?, _ unit: IngredientUnit?) -> RecipeIngredient {
        RecipeIngredient(ingredientStyleId: UUID(), amount: amount, quantity: quantity, unit: unit,
                         preparation: nil, isOptional: false, substituteNotes: nil)
    }

    private func show(_ amount: String, _ quantity: Double?, _ unit: IngredientUnit?,
                      servings: Int = 1, volume: VolumeUnit = .ml) -> String {
        AmountFormatter.display(line(amount, quantity, unit), servings: servings, volume: volume)
    }

    // MARK: - One test per unit

    func testMilliliters() {
        XCTAssertEqual(show("60ml", 60, .ml), "60ml")
        XCTAssertEqual(show("7.5ml", 7.5, .ml), "7.5ml")
        XCTAssertEqual(show("22ml", 22, .ml, servings: 6), "132ml")
        XCTAssertEqual(show("7.5ml", 7.5, .ml, servings: 3), "22.5ml")
    }

    func testOuncesUseTheBartenderFractionTable() {
        let cases: [(Double, String)] = [
            (7.5, "¼ oz"), (10, "⅓ oz"), (15, "½ oz"), (20, "⅔ oz"), (22, "¾ oz"), (22.5, "¾ oz"),
            (30, "1 oz"), (40, "1⅓ oz"), (45, "1½ oz"), (50, "1⅔ oz"), (60, "2 oz"), (75, "2½ oz"),
            (90, "3 oz"), (100, "3⅓ oz"), (150, "5 oz"), (29, "1 oz"),
        ]
        for (ml, expected) in cases {
            XCTAssertEqual(show("\(ml)ml", ml, .ml, volume: .oz), expected, "\(ml) ml")
        }
    }

    func testSmallPoursInOuncesModeAreTeaspoons() {
        XCTAssertEqual(show("5ml", 5, .ml, volume: .oz), "1 tsp")
        XCTAssertEqual(show("2.5ml", 2.5, .ml, volume: .oz), "½ tsp")
        XCTAssertEqual(show("1ml", 1, .ml, volume: .oz), "½ tsp")
        XCTAssertEqual(show("5ml", 5, .ml, servings: 2, volume: .oz), "⅓ oz")
    }

    func testOuncesScaleBeforeRounding() {
        XCTAssertEqual(show("22.5ml", 22.5, .ml, servings: 6, volume: .oz), "4½ oz")
        XCTAssertEqual(show("20ml", 20, .ml, servings: 3, volume: .oz), "2 oz")
    }

    func testDash() {
        XCTAssertEqual(show("1 dash", 1, .dash), "1 dash")
        XCTAssertEqual(show("2 dash", 2, .dash), "2 dashes")
        XCTAssertEqual(show("1 dash", 1, .dash, servings: 4), "4 dashes")
    }

    func testTeaspoon() {
        XCTAssertEqual(show("1 tsp", 1, .tsp), "1 tsp")
        XCTAssertEqual(show("1 tsp", 1, .tsp, servings: 3, volume: .oz), "3 tsp")
    }

    func testPinch() {
        XCTAssertEqual(show("1 pinch", 1, .pinch), "1 pinch")
        XCTAssertEqual(show("1 pinch", 1, .pinch, servings: 2), "2 pinches")
    }

    func testLeaf() {
        XCTAssertEqual(show("8 leaves", 8, .leaf), "8 leaves")
        XCTAssertEqual(show("8 leaves", 8, .leaf, servings: 2), "16 leaves")
        XCTAssertEqual(show("1 leaf", 1, .leaf), "1 leaf")
    }

    func testSprig() {
        XCTAssertEqual(show("1 sprig", 1, .sprig), "1 sprig")
        XCTAssertEqual(show("1 sprig", 1, .sprig, servings: 6), "6 sprigs")
    }

    func testPieceKeepsTheCatalogNoun() {
        XCTAssertEqual(show("1", 1, .piece), "1")
        XCTAssertEqual(show("1", 1, .piece, servings: 6), "6")
        XCTAssertEqual(show("1 wedge", 1, .piece), "1 wedge")
        XCTAssertEqual(show("1 wedge", 1, .piece, servings: 2), "2 wedges")
        XCTAssertEqual(show("4 slices", 4, .piece), "4 slices")
        XCTAssertEqual(show("4 slices", 4, .piece, servings: 3), "12 slices")
    }

    func testTopNeverScales() {
        XCTAssertEqual(show("top", nil, .top), "top")
        XCTAssertEqual(show("top", nil, .top, servings: 6, volume: .oz), "top")
    }

    // MARK: - Fallback and clamping

    func testUnstructuredLineFallsBackToAmount() {
        XCTAssertEqual(show("a splash", nil, nil), "a splash")
        XCTAssertEqual(show("a splash", nil, nil, servings: 4), "a splash × 4")
    }

    func testServingsAreClamped() {
        XCTAssertEqual(show("10ml", 10, .ml, servings: 0), "10ml")
        XCTAssertEqual(show("10ml", 10, .ml, servings: 99), "120ml")
    }

    func testEveryCatalogLineFormatsAtOneServingLikeItsAmount() throws {
        let recipes = try IngredientTaxonomy.loadRecipes(from: CatalogFixtures.recipesData())
        for ingredient in recipes.flatMap(\.ingredients) {
            XCTAssertNotNil(ingredient.unit, "\(ingredient.amount) has no structured unit")
            let shown = AmountFormatter.display(ingredient)
            // The catalog writes "2 dash"; everything else should match it exactly.
            if ingredient.unit == .dash {
                XCTAssertTrue(shown.hasPrefix(ingredient.amount), "\(shown) vs \(ingredient.amount)")
            } else {
                XCTAssertEqual(shown, ingredient.amount)
            }
            XCTAssertFalse(AmountFormatter.display(ingredient, servings: 6, volume: .oz).isEmpty)
        }
    }

    // MARK: - Decoding

    private func decode(_ json: String) throws -> RecipeIngredient {
        try JSONDecoder().decode(RecipeIngredient.self, from: Data(json.utf8))
    }

    private let styleId = "b70a6068-f6c9-5209-b599-dd300cafcb1e"

    func testDecodesStructuredFields() throws {
        let ingredient = try decode(#"{"ingredientStyleId":"\#(styleId)","amount":"60ml","quantity":60,"unit":"ml","isOptional":false}"#)
        XCTAssertEqual(ingredient.quantity, 60)
        XCTAssertEqual(ingredient.unit, .ml)
    }

    func testOlderCatalogWithoutStructuredFieldsStillDecodes() throws {
        let ingredient = try decode(#"{"ingredientStyleId":"\#(styleId)","amount":"60ml","isOptional":false}"#)
        XCTAssertNil(ingredient.quantity)
        XCTAssertNil(ingredient.unit)
        XCTAssertEqual(AmountFormatter.display(ingredient, servings: 2), "60ml × 2")
    }

    func testUnknownUnitDropsTheStructuredAmountNotTheRecipe() throws {
        let ingredient = try decode(#"{"ingredientStyleId":"\#(styleId)","amount":"1 barspoon","quantity":1,"unit":"barspoon","isOptional":false}"#)
        XCTAssertNil(ingredient.unit)
        XCTAssertNil(ingredient.quantity)
        XCTAssertEqual(AmountFormatter.display(ingredient), "1 barspoon")
    }

    func testInvalidQuantitiesAreDropped() throws {
        for quantity in ["0", "-5", "\"60\"", "null"] {
            let ingredient = try decode(#"{"ingredientStyleId":"\#(styleId)","amount":"60ml","quantity":\#(quantity),"unit":"ml","isOptional":false}"#)
            XCTAssertNil(ingredient.unit, quantity)
            XCTAssertNil(ingredient.quantity, quantity)
        }
        let top = try decode(#"{"ingredientStyleId":"\#(styleId)","amount":"top","quantity":30,"unit":"top","isOptional":false}"#)
        XCTAssertEqual(top.unit, .top)
        XCTAssertNil(top.quantity)
    }

    func testEncodingRoundTrips() throws {
        let original = line("1 wedge", 1, .piece)
        let decoded = try JSONDecoder().decode(RecipeIngredient.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(decoded, original)
    }

    // MARK: - Base spirit uses the structured amount

    func testMillilitersPreferStructuredFields() {
        XCTAssertEqual(AmountParsing.milliliters(of: line("2 oz", 60, .ml)), 60)
        XCTAssertNil(AmountParsing.milliliters(of: line("60ml", 2, .dash)))
        XCTAssertEqual(AmountParsing.milliliters(of: line("45ml", nil, nil)), 45)
    }
}
