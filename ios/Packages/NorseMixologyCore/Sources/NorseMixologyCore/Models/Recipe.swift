import Foundation

public enum GlassType: String, Codable, Sendable {
    case coupe, rocks, highball, martini, collins, hurricane, flute, mug
    case wineGlass
}

public enum Method: String, Codable, Sendable {
    case shake, stir, build, blend, throwMethod = "throw"
}

public enum Difficulty: String, Codable, Sendable {
    case easy, medium, advanced
}

/// The unit of a structured ingredient amount (issue #4). Mirrors `UNITS` in
/// the catalog's `validate.py`. `top` ("top up with") has no quantity.
public enum IngredientUnit: String, Codable, CaseIterable, Sendable {
    case ml, dash, tsp, pinch, leaf, sprig, piece, top
}

/// A single ingredient line within a `Recipe`. See `Data Model.md` §Recipe Data Model.
///
/// `amount` is the catalog's display string ("60ml", "1 wedge") and stays the
/// fallback. `quantity` and `unit` are the structured form the catalog added to
/// `/v1/`; both are optional so a line without them (or with a unit this app
/// doesn't know yet) still decodes, and is shown with `amount` as before.
public struct RecipeIngredient: Codable, Equatable, Sendable {
    public let ingredientStyleId: UUID
    public let amount: String
    public let quantity: Double?
    public let unit: IngredientUnit?
    public let preparation: String?
    public let isOptional: Bool
    public let substituteNotes: String?

    public init(
        ingredientStyleId: UUID,
        amount: String,
        quantity: Double? = nil,
        unit: IngredientUnit? = nil,
        preparation: String?,
        isOptional: Bool,
        substituteNotes: String?
    ) {
        self.ingredientStyleId = ingredientStyleId
        self.amount = amount
        self.quantity = quantity
        self.unit = unit
        self.preparation = preparation
        self.isOptional = isOptional
        self.substituteNotes = substituteNotes
    }

    private enum CodingKeys: String, CodingKey {
        case ingredientStyleId, amount, quantity, unit, preparation, isOptional, substituteNotes
    }

    /// Lenient about the structured fields only: an unknown unit or a
    /// malformed quantity drops both, never the whole catalog.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        ingredientStyleId = try container.decode(UUID.self, forKey: .ingredientStyleId)
        amount = try container.decode(String.self, forKey: .amount)
        preparation = try container.decodeIfPresent(String.self, forKey: .preparation)
        isOptional = try container.decode(Bool.self, forKey: .isOptional)
        substituteNotes = try container.decodeIfPresent(String.self, forKey: .substituteNotes)

        let rawUnit = try? container.decodeIfPresent(String.self, forKey: .unit)
        let rawQuantity = try? container.decodeIfPresent(Double.self, forKey: .quantity)
        let structured = Self.validated(quantity: rawQuantity, unit: rawUnit.flatMap(IngredientUnit.init(rawValue:)))
        quantity = structured.0
        unit = structured.1
    }

    /// `top` never has a quantity; every other unit needs a positive, finite one.
    static func validated(quantity: Double?, unit: IngredientUnit?) -> (Double?, IngredientUnit?) {
        switch unit {
        case nil:
            return (nil, nil)
        case .top:
            return (nil, .top)
        case let unit?:
            guard let quantity, quantity.isFinite, quantity > 0 else { return (nil, nil) }
            return (quantity, unit)
        }
    }
}

/// Bundled in `recipes.json`, seeded into local storage on first launch.
public struct Recipe: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let description: String
    public let glassType: GlassType
    public let method: Method
    public let ingredients: [RecipeIngredient]
    public let steps: [String]
    public let flavorProfile: FlavorProfile
    public let tags: [String]
    public let difficulty: Difficulty
    public let imageURL: String?

    public init(
        id: UUID,
        name: String,
        description: String,
        glassType: GlassType,
        method: Method,
        ingredients: [RecipeIngredient],
        steps: [String],
        flavorProfile: FlavorProfile,
        tags: [String],
        difficulty: Difficulty,
        imageURL: String?
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.glassType = glassType
        self.method = method
        self.ingredients = ingredients
        self.steps = steps
        self.flavorProfile = flavorProfile
        self.tags = tags
        self.difficulty = difficulty
        self.imageURL = imageURL
    }
}
