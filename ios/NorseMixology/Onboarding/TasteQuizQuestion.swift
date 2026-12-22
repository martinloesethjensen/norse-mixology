import NorseMixologyCore

/// The five taste questions, in a fixed order. The first option sets the axis
/// high (0.85), the second low (0.15), and "I like both" leaves it neutral.
struct TasteQuizQuestion: Identifiable {
    struct Option: Identifiable {
        let title: String
        /// Catalog drinks everyone has heard of, so the words mean something.
        let examples: String
        let glass: GlassType
        let tint: DrinkTint

        var id: String { title }
    }

    let axis: FlavorAxis
    let high: Option
    let low: Option

    var id: FlavorAxis { axis }

    static let all: [TasteQuizQuestion] = [
        TasteQuizQuestion(
            axis: .sweet,
            high: Option(title: "Sweet", examples: "Like a Piña Colada or an Amaretto Sour", glass: .hurricane, tint: .cream),
            low: Option(title: "Dry", examples: "Like a Martini or a Ranch Water", glass: .martini, tint: .clear)),
        TasteQuizQuestion(
            axis: .bitter,
            high: Option(title: "Bitter & bold", examples: "Like a Negroni or a Boulevardier", glass: .rocks, tint: .red),
            low: Option(title: "Smooth & mellow", examples: "Like a White Russian or a Gold Rush", glass: .rocks, tint: .cream)),
        TasteQuizQuestion(
            axis: .citrus,
            high: Option(title: "Bright & citrusy", examples: "Like a Daiquiri or a Margarita", glass: .coupe, tint: .gold),
            low: Option(title: "Rich & deep", examples: "Like a Manhattan or an Espresso Martini", glass: .coupe, tint: .coffee)),
        TasteQuizQuestion(
            axis: .smoky,
            high: Option(title: "Smoky & peaty", examples: "Like a Penicillin or a Mezcal Negroni", glass: .rocks, tint: .amber),
            low: Option(title: "Clean & crisp", examples: "Like a Gin & Tonic or a Tom Collins", glass: .collins, tint: .clear)),
        TasteQuizQuestion(
            axis: .herbal,
            high: Option(title: "Herbal & botanical", examples: "Like a Last Word or a Gin Basil Smash", glass: .coupe, tint: .green),
            low: Option(title: "Simple & spirit-forward", examples: "Like an Old Fashioned or a Rusty Nail", glass: .rocks, tint: .amber)),
    ]
}
