import Foundation

/// The one way the app says whether a drink can be made: "Ready",
/// "Swap 1 · Aperol for Campari" or "Needs Campari" (Ember Hall design).
public enum RecipeStatus: Equatable, Sendable {
    /// Every required ingredient is owned. A garnish or optional ingredient may be swapped or left out.
    case ready
    /// Makeable with `count` substitutions; `first` is named when it is the only one.
    case swap(count: Int, first: SubstitutionDetail?)
    /// Required ingredients nothing in the cabinet covers, in recipe order.
    case needs([IngredientStyle])

    public init(entry: CatalogEntry) {
        guard let match = entry.match else {
            self = .needs(entry.missing)
            return
        }
        // An exact match can still report a substitution the user told us to accept.
        let swaps = match.substitutions.filter { !$0.isOptional }
        self = match.matchType == .exact || swaps.isEmpty
            ? .ready
            : .swap(count: swaps.count, first: swaps.first)
    }

    /// "Ready" · "Swap 1" · "Needs Campari" · "Needs 3 ingredients"
    public var label: String {
        switch self {
        case .ready: return "Ready"
        case .swap(let count, _): return "Swap \(count)"
        case .needs(let styles):
            switch styles.count {
            case 0: return "Needs ingredients"
            case 1: return "Needs \(styles[0].name)"
            default: return "Needs \(styles.count) ingredients"
            }
        }
    }

    /// "Aperol for Campari", for a single swap only.
    public var detail: String? {
        guard case .swap(let count, let first) = self, count == 1, let first else { return nil }
        return "\(first.substitute.name) for \(first.required.name)"
    }
}
