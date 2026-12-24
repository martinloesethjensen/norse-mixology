import SwiftUI
import NorseMixologyCore

/// A recipe's glass on a raised tile, tinted by what is in it.
struct GlassTile: View {
    let recipe: Recipe
    var width: CGFloat = 60
    var height: CGFloat = 72
    var artSize: CGFloat = 38

    @Environment(RecipeBrowserViewModel.self) private var browser

    var body: some View {
        GlassArt(glass: recipe.glassType, tint: browser.tint(for: recipe))
            .frame(width: artSize, height: artSize)
            .frame(width: width, height: height)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DesignTokens.surfaceRaised))
    }
}

/// The one recipe card: status, name, then flavour and method in words. Used in
/// Recipes, Saved and "Make instead".
struct RecipeCard: View {
    let entry: CatalogEntry
    /// Replaces the flavour line, e.g. on "Make instead".
    var caption: String?

    @Environment(RecipeBrowserViewModel.self) private var browser
    @Environment(FavouritesViewModel.self) private var favourites
    @Environment(RecipeTakeViewModel.self) private var take

    private var recipe: Recipe { entry.recipe }
    /// Read from the shared model, not `entry`: a lazy list behind an open recipe can
    /// keep a card with its old entry after the cabinet changes.
    private var status: RecipeStatus { RecipeStatus(entry: browser.entry(for: entry.id) ?? entry) }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            GlassTile(recipe: recipe)

            VStack(alignment: .leading, spacing: 4) {
                StatusLabel(status: status)
                Text(verbatim: recipe.name)
                    .dsText(.title)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .multilineTextAlignment(.leading)
                Text(verbatim: caption ?? browser.flavorLine(for: recipe))
                    .dsText(.caption)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            marks
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(DesignTokens.surface))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Saved and rated: small, in the corner, and absent until the user does either.
    @ViewBuilder
    private var marks: some View {
        let rating = take.ratings[recipe.id]
        let isSaved = favourites.isFavourited(recipe.id)
        if rating != nil || isSaved {
            VStack(alignment: .trailing) {
                if isSaved {
                    Image(systemName: "heart.fill")
                        .accessibilityLabel("Saved")
                }
                Spacer(minLength: 0)
                if let rating {
                    Text(verbatim: "★ \(rating.ratingText)")
                        .accessibilityLabel("Your rating \(rating.ratingText)")
                }
            }
            .dsText(.caption)
            .foregroundStyle(DesignTokens.accent)
            .frame(maxHeight: 72)
        }
    }
}

/// A recipe opened by id from any tab, always against the cabinet as it is now.
struct RecipeScreen: View {
    let id: UUID

    @Environment(RecipeBrowserViewModel.self) private var browser

    var body: some View {
        if let entry = browser.entry(for: id) {
            RecipeDetailView(entry: entry)
        } else {
            ContentUnavailableView(
                "This recipe is no longer available",
                systemImage: "wineglass",
                description: Text("It has left the catalog.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .dsScreenBackground()
        }
    }
}
