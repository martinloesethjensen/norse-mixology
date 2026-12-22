import SwiftData
import XCTest
@testable import NorseMixologyCore

final class AppSchemaTests: XCTestCase {
    /// A new model has to be added to `AppSchema` and named here.
    func testSchemaListsEveryStoredModel() {
        XCTAssertEqual(Set(AppSchema.schema.entities.map(\.name)),
                       ["CabinetItem", "FavouriteRecipe", "ShoppingItem", "RecipeTake", "RecipePhoto"])
    }
}
