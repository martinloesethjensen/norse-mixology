import SwiftUI
import NorseMixologyCore

/// The home screen. Answers "what can I make?" first, then shows a few of those
/// drinks and the one bottle that would add the most.
struct TonightView: View {
    let onSeeRecipes: (RecipeBrowseState.Mode) -> Void
    let onOpenCabinet: () -> Void

    @Environment(RecipeBrowserViewModel.self) private var browser
    @Environment(CabinetViewModel.self) private var cabinet
    @Environment(ShoppingListViewModel.self) private var shopping
    @Environment(TaxonomyStore.self) private var taxonomyStore

    @State private var addedStyleName = ""
    @State private var addedCount = 0

    private enum Route: Hashable {
        case settings
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    if browser.entries.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: 240)
                            .accessibilityLabel("Loading recipes")
                    } else {
                        content
                    }
                }
                .padding(.horizontal, DesignTokens.gutter)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .dsScreenBackground()
            .transientNotice(String(localized: "\(addedStyleName) is on your shopping list"), trigger: addedCount)
            .sensoryFeedback(.success, trigger: addedCount)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { RecipeScreen(id: $0) }
            .navigationDestination(for: Route.self) { _ in SettingsView() }
            // Coming back from Settings can bring a new taste or pantry.
            .onAppear { browser.refresh(cabinet: cabinet.items, taxonomyStore: taxonomyStore) }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            RuneMark(lineWidth: 2)
                .frame(width: 28, height: 28)
            Text("Tonight")
                .dsText(.overline)
                .foregroundStyle(DesignTokens.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            NavigationLink(value: Route.settings) {
                Image(systemName: "gearshape")
                    .font(.body)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(DesignTokens.surface))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
    }

    @ViewBuilder
    private var content: some View {
        let ready = browser.availability.exact
        let swaps = browser.availability.swaps

        hero(ready: ready.count, swaps: swaps.count)

        if !ready.isEmpty {
            shelf(title: "Ready now", entries: ready, mode: .ready)
        } else if !swaps.isEmpty {
            shelf(title: "Ready with a swap", entries: swaps, mode: .close)
        }

        if !cabinet.isEmpty,
           let suggestion = browser.buyNext(listedStyleIds: shopping.listedStyleIds, limit: 1).first,
           suggestion.readyNow > 0 {
            oneBottleAway(suggestion)
        }
    }

    // MARK: - Hero

    private func hero(ready: Int, swaps: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if ready + swaps == 0 {
                Text(cabinet.isEmpty ? "What's on your shelves?" : "Nearly there")
                    .dsText(.display)
                Text(cabinet.isEmpty
                     ? "Add your bottles and this is where you'll see what you can make."
                     : "Another bottle or two and the first drinks show up here.")
                    .dsText(.body)
                    .foregroundStyle(DesignTokens.onHeroSecondary)
            } else {
                Text("You can make")
                    .dsText(.body)
                    .foregroundStyle(DesignTokens.onHeroSecondary)
                Text(ready > 0 ? ready : swaps, format: .number)
                    .dsText(.count)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: ready > 0 ? ready : swaps)
                Text(heroLine(ready: ready, swaps: swaps))
                    .dsText(.heading)
                if ready > 0, swaps > 0 {
                    Text("and \(swaps) more if you're happy to swap a bottle")
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.onHeroSecondary)
                        .padding(.top, 6)
                }
            }
            // The pantry alone can make a drink or two, so an empty cabinet always gets the nudge.
            if cabinet.isEmpty || ready + swaps == 0 {
                Button(action: onOpenCabinet) {
                    Text("Stock your cabinet")
                        .dsText(.heading)
                        .foregroundStyle(DesignTokens.hero)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 46)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DesignTokens.onHero))
                }
                .buttonStyle(.plain)
                .padding(.top, 14)
            }
        }
        .foregroundStyle(DesignTokens.onHero)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(alignment: .topTrailing) {
            RuneMark(color: DesignTokens.onHero.opacity(0.2), lineWidth: 7)
                .frame(width: 160, height: 160)
                .offset(x: 26, y: -10)
        }
        .background(DesignTokens.hero)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.large, style: .continuous))
    }

    private func heroLine(ready: Int, swaps: Int) -> LocalizedStringKey {
        if ready > 0 { return ready == 1 ? "cocktail right now" : "cocktails right now" }
        return swaps == 1 ? "cocktail with a swap" : "cocktails with a swap"
    }

    // MARK: - Ready now

    private func shelf(title: LocalizedStringKey, entries: [CatalogEntry], mode: RecipeBrowseState.Mode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .dsText(.heading)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("See all") { onSeeRecipes(mode) }
                    .dsText(.body)
                    .foregroundStyle(DesignTokens.accent)
                    .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(entries.prefix(10)) { entry in
                        NavigationLink(value: entry.id) { tile(entry.recipe) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, DesignTokens.gutter)
            }
            .padding(.horizontal, -DesignTokens.gutter)
        }
    }

    private func tile(_ recipe: Recipe) -> some View {
        let words = browser.flavorWords(for: recipe, limit: 1) + [recipe.method.pastTense]
        return VStack(alignment: .leading, spacing: 10) {
            GlassArt(glass: recipe.glassType, tint: browser.tint(for: recipe), lineWidth: 2)
                .frame(width: 70, height: 70)
                .frame(width: 150, height: 130)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(DesignTokens.surfaceRaised))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: recipe.name)
                    .dsText(.tileTitle)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(verbatim: words.joined(separator: " · "))
                    .dsText(.caption)
                    .foregroundStyle(DesignTokens.textSecondary)
            }
        }
        .frame(width: 150, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - One bottle away

    private func oneBottleAway(_ suggestion: BuyNextSuggestion) -> some View {
        let index = taxonomyStore.index
        let art = ShelfArt(category: index.categoryName(for: suggestion.style), family: index.familyName(for: suggestion.style))
        let names = suggestion.readyNowRecipeNames.prefix(3).joined(separator: ", ")
        let more = suggestion.readyNowRecipeNames.count - 3

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ShelfArtView(art: art)
                    .frame(width: 22, height: 36)
                    .frame(width: 48, height: 52)
                    .background(RoundedRectangle(cornerRadius: DesignTokens.Radius.medium, style: .continuous).fill(DesignTokens.surfaceRaised))
                VStack(alignment: .leading, spacing: 3) {
                    Text("One bottle away")
                        .dsText(.overline)
                        .foregroundStyle(DesignTokens.accent)
                    Text(suggestion.readyNow == 1
                         ? "\(suggestion.style.name) unlocks 1 cocktail"
                         : "\(suggestion.style.name) unlocks \(suggestion.readyNow) cocktails")
                        .dsText(.heading)
                        .foregroundStyle(DesignTokens.textPrimary)
                    Text(verbatim: more > 0 ? "\(names) +\(more)" : names)
                        .dsText(.caption)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            Button("Add to shopping list") {
                addedStyleName = suggestion.style.name
                withAnimation {
                    _ = shopping.add(suggestion.style, cabinetStyleIds: browser.cabinetStyleIds)
                }
                addedCount += 1
            }
            .buttonStyle(.dsOutline)
        }
        .dsCard(padding: 18, radius: 20)
    }
}
