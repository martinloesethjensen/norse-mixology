import Foundation

/// The colour a drink comes out in, worked out from its ingredients. Tints the
/// liquid in the glass drawings and the top of the recipe screen, so a Negroni
/// is red and a Mojito is green without a photo for either.
public enum DrinkTint: CaseIterable, Hashable, Sendable {
    // In tie-break order: a stronger-looking colour wins.
    case red, orange, amber, green, cream, coffee, violet, gold, clear

    public init(recipe: Recipe, index: TaxonomyIndex) {
        var scores: [DrinkTint: Double] = [:]
        for ingredient in recipe.ingredients where !ingredient.isOptional {
            guard let name = index.stylesById[ingredient.ingredientStyleId]?.name else { continue }
            let volume = Self.approximateMilliliters(ingredient)
            for (tint, pigments) in Self.pigments {
                if let strength = pigments[name] { scores[tint, default: 0] += strength * volume }
            }
        }
        var best = DrinkTint.clear
        var bestScore = Self.visibleThreshold
        for tint in Self.allCases {
            if let score = scores[tint], score > bestScore { (best, bestScore) = (tint, score) }
        }
        self = best
    }

    /// The liquid in a glass drawing. The same in both appearances: a drink doesn't change colour.
    public var liquid: UInt32 {
        switch self {
        case .red: return 0xB5453F
        case .orange: return 0xD9803A
        case .amber: return 0xC98A3A
        case .green: return 0x86A86B
        case .cream: return 0xE6D3B0
        case .coffee: return 0x7A5238
        case .violet: return 0x8E79B5
        case .gold: return 0xE0BE6A
        case .clear: return 0xC9D3D6
        }
    }

    /// The backdrop at the top of the recipe screen; `EmberPalette.onHero` text sits on it.
    public var hero: UInt32 {
        switch self {
        case .red: return 0x7A2630
        case .orange: return 0x6B3818
        case .amber: return 0x5C3F1A
        case .green: return 0x1F3A2A
        case .cream: return 0x4F4230
        case .coffee: return 0x38271D
        case .violet: return 0x3B3056
        case .gold: return 0x5A4A1C
        case .clear: return 0x2E363B
        }
    }

    // MARK: - Pigments

    /// Below this, nothing colours the drink enough to see.
    private static let visibleThreshold = 8.0

    /// How strongly each ingredient colours a drink, per millilitre. Keyed by
    /// style name, like `PantryStaple`; a name the catalog drops is simply never
    /// found, and an ingredient that isn't listed adds no colour.
    private static let pigments: [DrinkTint: [String: Double]] = [
        .red: [
            "Bitter Aperitif": 4, "Sweet/Rosso Vermouth": 1.5, "Grenadine": 6, "Cranberry Juice": 3, "Red Wine": 3,
            "Raspberry Liqueur": 4, "Crème de Cassis": 5, "Cherry Liqueur": 4, "Blackberry Liqueur": 5, "Sloe Gin": 4,
            "Raspberry Syrup": 5, "Ruby Port": 3, "Fresh Raspberry": 5, "Fresh Strawberry": 5, "Tomato Juice": 4,
            "Fresh Cherry": 3, "Peychaud's Bitters": 1.5,
        ],
        .orange: [
            "Bitter Aperitivo": 4, "Orange Juice": 1.6, "Fresh Mango": 4, "Fresh Peach": 3, "Passion Fruit Syrup": 3,
            "Fresh Passion Fruit": 3,
        ],
        .amber: [
            "Gold/Aged Rum": 1, "Dark/Molasses Rum": 1.5, "Spiced Rum": 1.1, "Bourbon": 1, "Rye Whiskey": 1,
            "Irish Whiskey": 1, "Scotch Blended Whisky": 1, "Scotch Single Malt (Islay)": 1,
            "Scotch Single Malt (Speyside)": 1, "Japanese Whisky": 1, "Tennessee Whiskey": 1, "VS Cognac": 1,
            "VSOP Cognac": 1, "Calvados": 1, "Añejo Tequila": 1, "Reposado Tequila": 0.6, "Amaretto": 1.2,
            "Orange Curaçao": 1, "Drambuie": 1, "Bénédictine": 1, "Light Amaro": 1.2, "Dark Amaro": 1.8, "Cynar": 1.8,
            "Oloroso Sherry": 1, "Tawny Port": 1.2, "Demerara Syrup": 1, "Ginger Ale": 0.5, "Black Tea": 1,
            "Hazelnut Liqueur": 1, "Honey Syrup": 0.8, "Falernum": 0.4,
        ],
        .green: [
            "Green Chartreuse": 2.2, "Crème de Menthe": 5, "Fresh Mint": 1, "Fresh Basil": 1, "Cucumber": 1,
            "Absinthe": 1,
        ],
        .cream: [
            "Heavy Cream": 5, "Irish Cream": 4, "Coconut Cream": 4, "Butter": 3,
        ],
        .coffee: [
            "Coffee Liqueur": 4, "Espresso": 8, "Cold Brew Coffee": 6, "Hot Coffee": 5, "Cola": 1.8, "Stout": 4,
            "Crème de Cacao": 1.5,
        ],
        .violet: [
            "Crème de Violette": 8,
        ],
        .gold: [
            "Galliano": 2, "Yellow Chartreuse": 1.6, "Pineapple Juice": 1.2, "Champagne/Sparkling Wine": 0.7,
            "Prosecco": 0.7, "Ginger Beer": 0.5, "Lemon Juice": 0.8, "Lime Juice": 0.6, "Grapefruit Juice": 0.9,
            "Fino Sherry": 0.5, "Dry Vermouth": 0.5, "Blanc Aperitif Wine": 0.7, "Fresh Pineapple": 1,
            "Fresh Apple": 1, "Orange Triple Sec": 0.3, "Orgeat": 0.5, "Ginger Syrup": 0.6,
            "Elderflower Liqueur": 0.5,
        ],
    ]

    /// A rough volume for every unit, so a sprig of mint or a top of soda counts too.
    private static func approximateMilliliters(_ ingredient: RecipeIngredient) -> Double {
        guard let unit = ingredient.unit else {
            return AmountParsing.milliliters(from: ingredient.amount) ?? 1
        }
        let quantity = ingredient.quantity ?? 1
        switch unit {
        case .ml, .dash: return quantity
        case .tsp: return quantity * 5
        case .leaf: return quantity * 4
        case .sprig: return quantity * 20
        case .piece: return quantity * 10
        case .top: return 90
        case .pinch: return 0
        }
    }
}
