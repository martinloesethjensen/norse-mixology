import SwiftUI
import NorseMixologyCore

/// Full recipe: the drink's own colour and glass on top, whether you can make it,
/// ingredients, method and your take. The bottom button is the next step — start
/// mixing, or sort out what is missing.
struct RecipeDetailView: View {
    let entry: CatalogEntry

    @Environment(TaxonomyStore.self) private var taxonomyStore
    @Environment(FavouritesViewModel.self) private var favourites
    @Environment(CabinetViewModel.self) private var cabinet
    @Environment(RecipeBrowserViewModel.self) private var browser
    @Environment(ShoppingListViewModel.self) private var shopping
    @Environment(RecipeTakeViewModel.self) private var take
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(VolumeUnit.storageKey) private var volumeUnit: VolumeUnit = .ml
    /// How many drinks the ingredient amounts are for. Resets when the screen closes.
    @State private var servings = 1
    @State private var addingStyle: IngredientStyle?
    @State private var addedCount = 0
    @State private var isMixing = false
    @State private var opensTakeAfterMixing = false
    @State private var isShowingTake = false
    @State private var heroPhoto: UIImage?
    @State private var heartIsPulsing = false
    @State private var heroIsUnderBar = true
    /// Read when the screen opens; Settings and the Cabinet edit the pantry elsewhere.
    @State private var pantryStaples = PantryStore.load()

    private static let heroHeight: CGFloat = 330
    /// Status bar and navigation bar together, roughly.
    private static let barHeight: CGFloat = 116

    private var recipe: Recipe { entry.recipe }
    private var status: RecipeStatus { RecipeStatus(entry: entry) }
    private var isFavourite: Bool { favourites.isFavourited(recipe.id) }

    var body: some View {
        let lines = ingredientLines
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: 28) {
                    titleBlock
                    statusCallout(lines)
                    ingredientsSection(lines)
                    if !recipe.steps.isEmpty { methodSection }
                    makeInsteadSection
                    takeRow
                }
                .padding(.horizontal, DesignTokens.gutter)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
        }
        .ignoresSafeArea(edges: .top)
        .hidesTopScrollEdge($heroIsUnderBar, until: Self.heroHeight - Self.barHeight)
        .dsScreenBackground()
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        // Our own buttons sit in the real bar. Hiding the bar instead brings the system
        // back button back when the recipe is opened from an active search.
        .toolbar { topButtons }
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .keepsSwipeBack()
        .task(id: take.photoCounts[recipe.id] ?? 0) { loadHeroPhoto() }
        .sheet(item: $addingStyle) { style in
            AddIngredientConfirmationView(style: style, cabinetViewModel: cabinet, taxonomyStore: taxonomyStore) {
                addingStyle = nil
                cabinetDidChange(announcement: String(localized: "Added to cabinet"))
            }
        }
        .sheet(isPresented: $isShowingTake) { TakeSheet(recipe: recipe) }
        .fullScreenCover(isPresented: $isMixing, onDismiss: {
            if opensTakeAfterMixing {
                opensTakeAfterMixing = false
                isShowingTake = true
            }
        }) {
            MixingView(recipe: recipe, ingredients: mixingIngredients(lines)) { opensTakeAfterMixing = true }
        }
        .sensoryFeedback(.success, trigger: addedCount)
    }

    // MARK: - Hero

    private var hero: some View {
        let tint = browser.tint(for: recipe)
        return ZStack(alignment: .bottom) {
            Color(hex: tint.hero)
            if let heroPhoto {
                Color.clear
                    .overlay {
                        Image(uiImage: heroPhoto)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
                    .accessibilityLabel("Your photo of \(recipe.name)")
            } else {
                GlassArt(glass: recipe.glassType, tint: tint, lineColor: DesignTokens.heroLine, lineWidth: 4)
                    .frame(width: 210, height: 210)
                    .padding(.bottom, 22)
            }
        }
        .frame(height: Self.heroHeight)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    /// The first photo in "My take" replaces the drawing: it is your drink, after all.
    private func loadHeroPhoto() {
        guard let first = take.photos(for: recipe.id).first else {
            heroPhoto = nil
            return
        }
        heroPhoto = UIImage(data: take.fullImage(id: first.id) ?? first.thumbnail)
    }

    @ToolbarContentBuilder
    private var topButtons: some ToolbarContent {
        if #available(iOS 26.0, *) {
            // The buttons bring their own dark circle, so the system's glass stays off.
            ToolbarItem(placement: .topBarLeading) { backButton }
                .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) { heartButton }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { backButton }
            ToolbarItem(placement: .topBarTrailing) { heartButton }
        }
    }

    private var backButton: some View {
        roundButton("chevron.left", color: DesignTokens.onHero) { dismiss() }
            .accessibilityLabel("Back")
    }

    private var heartButton: some View {
        roundButton(isFavourite ? "heart.fill" : "heart", color: DesignTokens.heroLine, action: toggleFavourite)
            .scaleEffect(heartIsPulsing ? 1.2 : 1)
            .sensoryFeedback(.impact(weight: .medium), trigger: isFavourite)
            .accessibilityLabel(isFavourite ? "Remove from saved" : "Save")
    }

    private func roundButton(_ symbol: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                // Solid enough, with an edge, to stay a button over the text that scrolls under it.
                .background(Circle().fill(Color(hex: EmberPalette.background.dark).opacity(0.95)))
                .overlay(Circle().strokeBorder(Color(hex: EmberPalette.border.dark), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func toggleFavourite() {
        favourites.toggle(recipe)
        guard !reduceMotion else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) { heartIsPulsing = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { heartIsPulsing = false }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: recipe.name)
                .dsText(.hero)
                .foregroundStyle(DesignTokens.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: factsLine)
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
            if !recipe.description.isEmpty {
                Text(verbatim: recipe.description)
                    .dsText(.body)
                    .lineSpacing(4)
                    .foregroundStyle(DesignTokens.textPrimary.opacity(0.85))
                    .padding(.top, 4)
            }
        }
    }

    /// "Rocks glass · Stirred · Easy · ★ 4"
    private var factsLine: String {
        let glass: String
        switch recipe.glassType {
        case .rocks, .martini: glass = String(localized: "\(recipe.glassType.displayName) glass")
        default: glass = recipe.glassType.displayName
        }
        var facts = [glass, recipe.method.pastTense, recipe.difficulty.displayName]
        if let rating = take.ratings[recipe.id] { facts.append("★ \(rating.ratingText)") }
        return facts.joined(separator: " · ")
    }

    // MARK: - Status

    private func statusCallout(_ lines: [IngredientLine]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            StatusDot(color: status.color, isHollow: status.isHollow, size: 9)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: calloutTitle)
                    .dsText(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(status.color)
                ForEach(calloutNotes(lines), id: \.self) { note in
                    Text(verbatim: note)
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.textPrimary.opacity(0.85))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(status.tint))
        .accessibilityElement(children: .combine)
    }

    private var calloutTitle: String {
        switch status {
        case .ready: return String(localized: "Ready · you have everything")
        default: return [status.label, status.detail].compactMap { $0 }.joined(separator: " · ")
        }
    }

    private func calloutNotes(_ lines: [IngredientLine]) -> [String] {
        switch status {
        case .ready:
            let names = lines.filter(\.isPantry).map(\.name)
            guard !names.isEmpty else { return [] }
            let list = names.formatted(.list(type: .and))
            return [names.count == 1
                    ? String(localized: "\(list) comes from your pantry.")
                    : String(localized: "\(list) come from your pantry.")]
        case .swap:
            return entry.substitutions.map { substitution in
                [substitution.note, substitution.ratioHint].compactMap { $0 }.joined(separator: " ")
            }
        case .needs(let styles):
            switch styles.count {
            case 0: return []
            case 1: return [String(localized: "Everything else is on your shelves or in your pantry.")]
            default: return [styles.map(\.name).formatted(.list(type: .and))]
            }
        }
    }

    // MARK: - Ingredients

    private struct IngredientLine: Identifiable {
        let id: Int
        let name: String
        let style: IngredientStyle?
        let ingredient: RecipeIngredient
        let coverage: IngredientRowView.Coverage

        var isPantry: Bool {
            if case .pantry = coverage { return true }
            return false
        }
    }

    private var ingredientLines: [IngredientLine] {
        let index = taxonomyStore.index
        let onShelves = Set(cabinet.items.map(\.ingredientStyleId))
        let pantryOnly = Pantry.pantryOnlyStyleIds(staples: pantryStaples, cabinetStyleIds: onShelves, index: index)
        let missing = Set(entry.missing.map(\.id))
        let rows = RecipeAvailability.rows(for: recipe, substitutions: entry.substitutions, cabinetStyleIds: browser.cabinetStyleIds)

        return rows.map { row in
            let style = index.stylesById[row.ingredient.ingredientStyleId]
            let name = style?.name ?? String(localized: "Unknown ingredient")
            let coverage: IngredientRowView.Coverage
            if let substitution = row.substitution {
                coverage = .swap(substitution)
            } else if row.status == .exact {
                coverage = pantryOnly.contains(row.ingredient.ingredientStyleId)
                    ? .pantry(source: PantryStaple.allCases.first { $0.styleNames.contains(name) }?.displayName)
                    : .have
            } else {
                coverage = missing.contains(row.ingredient.ingredientStyleId) ? .missing : .optional
            }
            return IngredientLine(id: row.id, name: name, style: style, ingredient: row.ingredient, coverage: coverage)
        }
    }

    private func ingredientsSection(_ lines: [IngredientLine]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                sectionHeading("Ingredients")
                Spacer()
                unitToggle
            }
            servingsStepper
                .padding(.bottom, 4)

            ForEach(lines) { line in
                IngredientRowView(
                    name: line.name,
                    ingredient: line.ingredient,
                    coverage: line.coverage,
                    servings: servings,
                    pantryTip: PantryStaple.tip(forStyleNamed: line.name),
                    isListed: line.style.map { shopping.contains(styleId: $0.id) } ?? false,
                    onAdd: { if let style = line.style { add([style]) } },
                    onAddWithBrand: { addingStyle = line.style },
                    onToggleListed: { if let style = line.style { toggleListed(style) } }
                )
            }

            if !entry.missing.isEmpty {
                Button(action: addMissingToList) {
                    Text(verbatim: listButtonTitle)
                }
                .buttonStyle(.dsOutline)
                .disabled(unlistedMissing.isEmpty)
                .padding(.top, 12)
            }
        }
    }

    private var unitToggle: some View {
        HStack(spacing: 2) {
            ForEach(VolumeUnit.allCases, id: \.self) { unit in
                let isOn = unit == volumeUnit
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { volumeUnit = unit }
                } label: {
                    Text(verbatim: unit.rawValue)
                        .dsText(.caption)
                        .fontWeight(isOn ? .semibold : .regular)
                        .foregroundStyle(isOn ? DesignTokens.textPrimary : DesignTokens.textSecondary)
                        .frame(minWidth: 40, minHeight: 28)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(isOn ? DesignTokens.surfaceRaised : Color.clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(unit == .ml ? "Millilitres" : "Ounces")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(DesignTokens.surface))
    }

    /// "Makes 1" … "Makes 12": scales every amount for a batch.
    private var servingsStepper: some View {
        Stepper(value: $servings, in: AmountFormatter.servingsRange) {
            Text("Makes \(servings)")
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
                .monospacedDigit()
        }
        .accessibilityLabel("Number of drinks")
        .accessibilityValue("\(servings)")
    }

    private var unlistedMissing: [IngredientStyle] {
        entry.missing.filter { !shopping.contains(styleId: $0.id) }
    }

    private var listButtonTitle: String {
        if unlistedMissing.isEmpty { return String(localized: "On your shopping list") }
        if entry.missing.count == 1 { return String(localized: "Add \(entry.missing[0].name) to shopping list") }
        return String(localized: "Add all \(entry.missing.count) to shopping list")
    }

    // MARK: - Method

    private var methodSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeading("Method")
            ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(verbatim: "\(index + 1)")
                        .dsText(.title)
                        .foregroundStyle(DesignTokens.accent)
                        .frame(minWidth: 22, alignment: .leading)
                        .accessibilityHidden(true)
                    Text(verbatim: step)
                        .dsText(.heading)
                        .fontWeight(.regular)
                        .lineSpacing(4)
                        .foregroundStyle(DesignTokens.textPrimary)
                        .accessibilityLabel("Step \(index + 1): \(step)")
                }
            }
        }
    }

    // MARK: - Make instead

    @ViewBuilder
    private var makeInsteadSection: some View {
        if let alternative = MakeInstead.best(for: entry, among: browser.availability.exact) {
            VStack(alignment: .leading, spacing: 10) {
                sectionHeading("Make instead, right now")
                NavigationLink(value: alternative.id) { RecipeCard(entry: alternative) }
                    .buttonStyle(.plain)
            }
        }
    }

    // MARK: - My take

    private var takeRow: some View {
        let rating = take.ratings[recipe.id]
        let hasNote = take.hasNotes.contains(recipe.id)
        let photos = take.photoCounts[recipe.id] ?? 0
        let isStarted = rating != nil || hasNote || photos > 0

        return Button {
            isShowingTake = true
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("My take")
                        .dsText(.heading)
                        .foregroundStyle(DesignTokens.textPrimary)
                    Text(takeSummary(hasNote: hasNote, photos: photos))
                        .dsText(.caption)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                RatingStars(rating: rating ?? 0, font: .subheadline)
            }
            .padding(16)
            .background {
                let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                if isStarted {
                    shape.fill(DesignTokens.surface)
                } else {
                    shape.strokeBorder(DesignTokens.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Rate it, add notes and photos")
    }

    private func takeSummary(hasNote: Bool, photos: Int) -> LocalizedStringKey {
        if hasNote { return "\(take.notes(for: recipe.id))" }
        if photos == 1 { return "1 photo" }
        if photos > 1 { return "\(photos) photos" }
        return "Made it? Rate it, add a note or a photo."
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        Group {
            if entry.match != nil {
                Button("Start mixing") { isMixing = true }
                    .buttonStyle(.dsPrimary)
                    .disabled(recipe.steps.isEmpty)
            } else {
                HStack(spacing: 10) {
                    Button { add(entry.missing) } label: {
                        Text(entry.missing.count == 1 ? "I have it" : "I have these")
                    }
                    .buttonStyle(DSOutlineButtonStyle(minHeight: 50))
                    Button(action: addMissingToList) {
                        Text(unlistedMissing.isEmpty ? "On your list" : "Add to list")
                    }
                    .buttonStyle(.dsPrimary)
                    .disabled(unlistedMissing.isEmpty)
                }
            }
        }
        .padding(.horizontal, DesignTokens.gutter)
        .padding(.vertical, 12)
        .background(alignment: .top) {
            DesignTokens.background
                .overlay(alignment: .top) { Rectangle().fill(DesignTokens.surfaceRaised).frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func mixingIngredients(_ lines: [IngredientLine]) -> [MixingView.Ingredient] {
        lines
            // An unowned garnish isn't something to gather.
            .filter { $0.coverage != .optional }
            .map { line in
                var name = line.name
                let preparation = line.ingredient.preparation.flatMap { $0.isEmpty ? nil : $0 }
                if case .swap(let substitution) = line.coverage { name = substitution.substitute.name }
                return MixingView.Ingredient(
                    id: line.id, name: name,
                    amount: AmountFormatter.display(line.ingredient, servings: servings, volume: volumeUnit),
                    preparation: preparation)
            }
    }

    // MARK: - Changes

    private func toggleListed(_ style: IngredientStyle) {
        if shopping.contains(styleId: style.id) {
            shopping.remove(styleId: style.id)
        } else {
            shopping.add(style, cabinetStyleIds: browser.cabinetStyleIds)
        }
    }

    private func addMissingToList() {
        guard shopping.addAll(entry.missing, cabinetStyleIds: browser.cabinetStyleIds) > 0 else { return }
        addedCount += 1
    }

    private func add(_ styles: [IngredientStyle]) {
        let added = cabinet.addAll(styles, taxonomyStore: taxonomyStore)
        guard added > 0 else { return }
        cabinetDidChange(announcement: added == 1
                         ? String(localized: "Added to cabinet")
                         : String(localized: "Added \(added) ingredients to cabinet"))
    }

    /// Shared tail of every add-to-cabinet path: re-match, drop shopping items that are now owned, confirm.
    private func cabinetDidChange(announcement: String) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            browser.refresh(cabinet: cabinet.items, taxonomyStore: taxonomyStore)
        }
        shopping.pruneOwned(cabinetStyleIds: Set(cabinet.items.map(\.ingredientStyleId)))
        addedCount += 1
        AccessibilityNotification.Announcement(announcement).post()
    }

    private func sectionHeading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .dsText(.heading)
            .foregroundStyle(DesignTokens.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// "My take" as a sheet: rating, notes and photos.
private struct TakeSheet: View {
    let recipe: Recipe

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(verbatim: recipe.name)
                        .dsText(.display)
                        .foregroundStyle(DesignTokens.textPrimary)
                    MyTakeSection(recipe: recipe)
                }
                .padding(DesignTokens.gutter)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .dsScreenBackground()
            .navigationTitle("My take")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private extension View {
    /// iOS 26 frosts whatever scrolls behind a navigation bar, which would put a pale
    /// strip across the hero. Text still needs it to keep the clock readable.
    @ViewBuilder
    func hidesTopScrollEdge(_ isHidden: Binding<Bool>, until offset: CGFloat) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(isHidden.wrappedValue, for: .top)
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y < offset } action: { _, isAbove in
                    isHidden.wrappedValue = isAbove
                }
        } else {
            self
        }
    }
}
