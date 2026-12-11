import Foundation

/// How volumes are shown. Stored in `UserDefaults` under `storageKey`
/// (Settings → Measurements); the catalog itself is always in millilitres.
public enum VolumeUnit: String, CaseIterable, Sendable {
    case ml, oz

    public static let storageKey = "volumeUnit"
}

/// Turns a `RecipeIngredient` into the text on its recipe row, scaled for a
/// batch and in the chosen volume unit (issue #4).
///
/// - `ml` lines convert to bartender ounces (30 ml = 1 oz) rounded to the
///   nearest ¼, ⅓, ½, ⅔ or ¾; pours under 6 ml are shown in teaspoons.
/// - Counted units (dash, leaf, sprig, pinch, tsp, piece) multiply and
///   pluralise; a piece keeps the catalog's noun ("1 wedge" → "2 wedges").
/// - `top` never scales.
/// - A line without a structured amount shows the catalog's `amount`, with
///   "× N" for a batch so it is never silently understated.
public enum AmountFormatter {
    public static let servingsRange = 1...12
    static let millilitersPerOunce = 30.0
    static let millilitersPerTeaspoon = 5.0

    public static func display(_ ingredient: RecipeIngredient, servings: Int = 1, volume: VolumeUnit = .ml) -> String {
        let servings = min(max(servings, servingsRange.lowerBound), servingsRange.upperBound)
        guard let unit = ingredient.unit else {
            return servings == 1 ? ingredient.amount : "\(ingredient.amount) × \(servings)"
        }
        if unit == .top { return ingredient.amount }
        guard let quantity = ingredient.quantity else { return ingredient.amount }
        let total = quantity * Double(servings)

        switch unit {
        case .ml:
            return volume == .oz ? ounces(fromMilliliters: total) : "\(decimal(total))ml"
        case .dash:
            return counted(total, singular: "dash", plural: "dashes")
        case .tsp:
            return "\(count(total)) tsp"
        case .pinch:
            return counted(total, singular: "pinch", plural: "pinches")
        case .leaf:
            return counted(total, singular: "leaf", plural: "leaves")
        case .sprig:
            return counted(total, singular: "sprig", plural: "sprigs")
        case .piece:
            guard let noun = pieceNoun(in: ingredient.amount) else { return count(total) }
            let singular = noun.hasSuffix("s") ? String(noun.dropLast()) : noun
            return counted(total, singular: singular, plural: singular + "s")
        case .top:
            return ingredient.amount
        }
    }

    /// 22 ml → "¾ oz", 45 ml → "1½ oz", 5 ml → "1 tsp".
    static func ounces(fromMilliliters ml: Double) -> String {
        // A 5 ml barspoon reads better as "1 tsp" than as "⅙ oz".
        if ml < 6 {
            let teaspoons = max(0.5, (ml / millilitersPerTeaspoon * 2).rounded() / 2)
            return "\(count(teaspoons)) tsp"
        }
        let oz = ml / millilitersPerOunce
        var whole = oz.rounded(.down)
        let fraction = oz - whole
        let table: [(value: Double, glyph: String)] = [
            (0, ""), (0.25, "¼"), (1.0 / 3, "⅓"), (0.5, "½"), (2.0 / 3, "⅔"), (0.75, "¾"), (1, "")
        ]
        var best = table[0]
        for entry in table where abs(entry.value - fraction) <= abs(best.value - fraction) {
            best = entry
        }
        if best.value == 1 { whole += 1 }
        let wholeText = whole > 0 ? String(Int(whole)) : ""
        return "\(wholeText)\(best.glyph) oz"
    }

    /// The words after the leading number of a piece amount ("4 slices" → "slices").
    static func pieceNoun(in amount: String) -> String? {
        guard let range = amount.range(of: #"^\s*[0-9]+(\.[0-9]+)?\s*"#, options: .regularExpression) else { return nil }
        let noun = amount[range.upperBound...].trimmingCharacters(in: .whitespaces)
        return noun.isEmpty ? nil : noun
    }

    private static func counted(_ value: Double, singular: String, plural: String) -> String {
        "\(count(value)) \(value == 1 ? singular : plural)"
    }

    /// Whole numbers plain, halves as "½", anything else to one decimal.
    static func count(_ value: Double) -> String {
        let whole = value.rounded(.down)
        if value == whole { return String(Int(whole)) }
        if abs(value - whole - 0.5) < 0.001 { return whole > 0 ? "\(Int(whole))½" : "½" }
        return decimal(value)
    }

    /// "60", "7.5" — at most one decimal, never a locale-dependent separator.
    static func decimal(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded(.down) { return String(Int(rounded)) }
        return String(format: "%.1f", rounded)
    }
}
