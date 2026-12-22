import XCTest
@testable import NorseMixologyCore

final class TasteRankingTests: XCTestCase {
    private func flavor(
        sweetness: Double = 0.5, bitterness: Double = 0.5, smokiness: Double = 0.5,
        citrus: Double = 0.5, herbal: Double = 0.5, oaky: Double = 0
    ) -> FlavorProfile {
        FlavorProfile(
            sweetness: sweetness, bitterness: bitterness, smokiness: smokiness,
            citrus: citrus, floral: 0, spice: 0, herbal: herbal, fruity: 0, oaky: oaky, abv: 40
        )
    }

    private func recipe(name: String, flavorProfile: FlavorProfile) -> Recipe {
        Recipe(
            id: UUID(), name: name, description: "", glassType: .rocks, method: .stir,
            ingredients: [], steps: [], flavorProfile: flavorProfile, tags: [],
            difficulty: .easy, imageURL: nil
        )
    }

    func testSimilarityIgnoresUnquizzedAxes() {
        let a = flavor(oaky: 0.1)
        let b = flavor(oaky: 0.9)
        let profile = UserTasteProfile(sweetness: 0.9, hasCompletedOnboarding: true)
        XCTAssertEqual(TasteRanking.similarity(profile, to: a), TasteRanking.similarity(profile, to: b), accuracy: 0.0001)
    }

    private func order(_ recipes: [Recipe], toward profile: UserTasteProfile) -> [String] {
        TasteRanking.sorted(recipes, toward: profile) { $0.flavorProfile }.map(\.name)
    }

    func testSweeterRecipeComesFirstForSweetLeaningProfile() {
        let recipes = [recipe(name: "Dry", flavorProfile: flavor(sweetness: 0.1)), recipe(name: "Sweet", flavorProfile: flavor(sweetness: 0.9))]
        XCTAssertEqual(order(recipes, toward: UserTasteProfile(sweetness: 0.9, hasCompletedOnboarding: true)), ["Sweet", "Dry"])
    }

    func testOrderIsKeptWhenOnlyAnUnquizzedAxisDiffers() {
        let recipes = [recipe(name: "First", flavorProfile: flavor(oaky: 0.1)), recipe(name: "Second", flavorProfile: flavor(oaky: 0.9))]
        XCTAssertEqual(order(recipes, toward: UserTasteProfile(bitterness: 0.9, hasCompletedOnboarding: true)), ["First", "Second"])
    }

    func testUncompletedOrSkippedProfileKeepsTheOrder() {
        let recipes = [recipe(name: "A", flavorProfile: flavor(sweetness: 0.1)), recipe(name: "B", flavorProfile: flavor(sweetness: 0.9))]
        XCTAssertEqual(order(recipes, toward: .neutral), ["A", "B"])
        XCTAssertEqual(order(recipes, toward: UserTasteProfile(sweetness: 0.9, hasCompletedOnboarding: false)), ["A", "B"])
        XCTAssertEqual(order(recipes, toward: UserTasteProfile(hasCompletedOnboarding: true)), ["A", "B"], "Skip path: all axes 0.5")
    }
}
