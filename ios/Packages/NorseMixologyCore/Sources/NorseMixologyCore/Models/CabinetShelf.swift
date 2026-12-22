import Foundation

/// The shelves of the Cabinet tab, top to bottom. Catalog categories the app
/// doesn't know yet land on `other`, so nothing owned is ever hidden.
public enum CabinetShelf: CaseIterable, Hashable, Sendable {
    case spirits, liqueurs, wine, mixers, fresh, garnish, other

    public init(category: String) {
        switch category {
        case "Spirit": self = .spirits
        case "Liqueur": self = .liqueurs
        case "Wine & Fortified": self = .wine
        case "Mixer", "Syrup": self = .mixers
        case "Fruit": self = .fresh
        case "Garnish": self = .garnish
        default: self = .other
        }
    }

    public var displayName: String {
        switch self {
        case .spirits: return "Spirits"
        case .liqueurs: return "Liqueurs"
        case .wine: return "Wine & fortified"
        case .mixers: return "Mixers & syrups"
        case .fresh: return "Fruit & herbs"
        case .garnish: return "Garnish & bitters"
        case .other: return "Other"
        }
    }
}

/// Which outline a shelf tile draws, picked from the taxonomy names. The app
/// target owns the drawings.
public enum ShelfArt: CaseIterable, Sendable {
    case tallBottle, squareBottle, roundBottle, wineBottle
    case can, carton, jar, dropper
    case citrus, berry, tropical, herb, peel, olive, spice

    public init(category: String, family: String) {
        switch (category, family) {
        case ("Spirit", "Whiskey"), ("Spirit", "Tequila & Mezcal"): self = .squareBottle
        case ("Spirit", "Brandy & Cognac"), ("Spirit", "Rum"): self = .roundBottle
        case ("Spirit", _): self = .tallBottle
        case ("Liqueur", "Amaro/Aperitif"), ("Liqueur", "Herbal"): self = .tallBottle
        case ("Liqueur", _): self = .roundBottle
        case ("Wine & Fortified", _): self = .wineBottle
        case ("Mixer", "Carbonated"), ("Mixer", "Beer"): self = .can
        case ("Mixer", _): self = .carton
        case ("Syrup", _): self = .jar
        case ("Fruit", "Citrus"): self = .citrus
        case ("Fruit", "Tropical"): self = .tropical
        case ("Fruit", "Herbs"): self = .herb
        case ("Fruit", _): self = .berry
        case ("Garnish", "Bitters"): self = .dropper
        case ("Garnish", "Citrus"): self = .peel
        case ("Garnish", "Savory"): self = .olive
        case ("Garnish", _): self = .spice
        default: self = .tallBottle
        }
    }
}
