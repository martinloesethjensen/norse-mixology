import SwiftData

/// The persistent models, listed once so the app, its previews and the tests
/// open the same store. Add every new `@Model` here.
public enum AppSchema {
    public static let models: [any PersistentModel.Type] = [
        CabinetItem.self, FavouriteRecipe.self, ShoppingItem.self, RecipeTake.self, RecipePhoto.self,
    ]

    public static var schema: Schema { Schema(models) }
}
