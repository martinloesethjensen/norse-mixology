import SwiftUI
import NorseMixologyCore

extension RecipeFilter.Criterion {
    /// Chip / filter-row text. Tags are catalog slugs ("spirit-forward").
    func label(familyNamesById: [UUID: String]) -> String {
        switch self {
        case .tag(let tag): return tag.replacingOccurrences(of: "-", with: " ").capitalized
        case .strength(let strength): return strength.displayName
        case .baseFamily(let id): return familyNamesById[id] ?? String(localized: "Unknown spirit")
        case .glass(let glass): return glass.displayName
        case .method(let method): return method.displayName
        case .difficulty(let difficulty): return difficulty.displayName
        case .myRating(let rating): return rating.displayName
        }
    }
}

/// The Recipes tab: Ready, Close (a swap or one bottle away) or All. Search and
/// filters apply to all three.
struct RecipeBrowserView: View {
    @Environment(RecipeBrowserViewModel.self) private var viewModel
    @Environment(RecipeTakeViewModel.self) private var take
    @Environment(CabinetViewModel.self) private var cabinet

    @State private var isPresentingFilters = false

    var body: some View {
        @Bindable var viewModel = viewModel
        let visible = viewModel.visible

        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    SegmentBar(segments: segments(visible), selection: $viewModel.browseState.mode)
                        .padding(.horizontal, DesignTokens.gutter)
                    chipRow
                    sections(visible)
                        .padding(.horizontal, DesignTokens.gutter)
                }
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .dsScreenBackground()
            .navigationTitle("Recipes")
            // `.large` starts collapsed under an always-visible search field until you pull down;
            // this keeps the full-size title in the bar's own row.
            .toolbarTitleDisplayMode(.inlineLarge)
            .searchable(text: $viewModel.browseState.filter.query,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: Text("Cocktails or ingredients"))
            .navigationDestination(for: UUID.self) { RecipeScreen(id: $0) }
        }
        .onChange(of: take.ratings, initial: true) { viewModel.ratings = take.ratings }
        .sheet(isPresented: $isPresentingFilters) {
            RecipeFilterSheet()
                .presentationDetents([.medium, .large])
        }
    }

    private func segments(_ visible: GroupedAvailability) -> [SegmentBar<RecipeBrowseState.Mode>.Segment] {
        [
            .init(value: .ready, title: "Ready", count: visible.exact.count),
            .init(value: .close, title: "Close", count: visible.swaps.count + visible.missing1.count),
            .init(value: .all, title: "All", count: visible.allIds.count),
        ]
    }

    // MARK: - Chips

    private var chipRow: some View {
        let filter = viewModel.browseState.filter
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: Text("Filters"), systemImage: "line.3.horizontal.decrease", isOn: false) {
                    isPresentingFilters = true
                }
                ForEach(filter.criteria, id: \.self) { criterion in
                    FilterChip(title: label(criterion), isOn: true, showsRemove: true) { toggle(criterion) }
                        .accessibilityHint("Removes this filter")
                }
                if viewModel.hasTaste {
                    FilterChip(title: Text("For my taste"), isOn: viewModel.tasteOnly, showsRemove: true) {
                        withAnimation(.easeOut(duration: 0.18)) { viewModel.tasteOnly.toggle() }
                    }
                }
                ForEach(quickFilters.filter { !filter.contains($0) }, id: \.self) { criterion in
                    FilterChip(title: label(criterion), isOn: false) { toggle(criterion) }
                }
            }
            .padding(.horizontal, DesignTokens.gutter)
        }
    }

    /// The filters people reach for most, one tap away. The rest are in the sheet.
    private let quickFilters: [RecipeFilter.Criterion] = [
        .method(.stir), .method(.shake), .tag("refreshing"), .tag("sour"), .difficulty(.easy), .strength(.noABV),
    ]

    private func label(_ criterion: RecipeFilter.Criterion) -> Text {
        if case .method(let method) = criterion { return Text(verbatim: method.pastTense) }
        return Text(verbatim: criterion.label(familyNamesById: viewModel.familyNamesById))
    }

    private func toggle(_ criterion: RecipeFilter.Criterion) {
        withAnimation(.easeOut(duration: 0.18)) { viewModel.browseState.filter.toggle(criterion) }
    }

    // MARK: - Lists

    @ViewBuilder
    private func sections(_ visible: GroupedAvailability) -> some View {
        switch viewModel.browseState.mode {
        case .ready:
            if visible.exact.isEmpty {
                empty(hasMore: !visible.isEmpty)
            } else {
                readySection(visible)
            }
        case .close:
            if visible.swaps.isEmpty && visible.missing1.isEmpty {
                empty(hasMore: !visible.isEmpty)
            } else {
                closeSections(visible)
            }
        case .all:
            if visible.isEmpty {
                empty(hasMore: false)
            } else {
                readySection(visible)
                closeSections(visible)
                section("Two bottles away", visible.missing2)
                section("Further off", visible.missing3Plus)
            }
        }
    }

    @ViewBuilder
    private func readySection(_ visible: GroupedAvailability) -> some View {
        section(viewModel.hasTaste ? "Ready · best for your taste first" : "Ready", visible.exact)
    }

    @ViewBuilder
    private func closeSections(_ visible: GroupedAvailability) -> some View {
        section("Close · with a swap", visible.swaps)
        section("Close · one bottle away", visible.missing1)
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, _ entries: [CatalogEntry]) -> some View {
        if !entries.isEmpty {
            Text(title)
                .dsText(.overline)
                .foregroundStyle(DesignTokens.textSecondary)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            ForEach(entries) { entry in
                NavigationLink(value: entry.id) { RecipeCard(entry: entry) }
                    .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func empty(hasMore: Bool) -> some View {
        Group {
            if viewModel.isFiltering && !hasMore {
                NoMatchingRecipesView(onClear: viewModel.clearFilters)
            } else {
                ContentUnavailableView {
                    Label(emptyTitle, systemImage: "wineglass")
                } description: {
                    Text(emptyDescription)
                } actions: {
                    Button("See all recipes") { viewModel.browseState.mode = .all }
                        .buttonStyle(.dsPrimary)
                        .frame(maxWidth: 280)
                }
            }
        }
        .padding(.top, 40)
    }

    private var emptyTitle: LocalizedStringKey {
        if viewModel.isFiltering { return "Nothing here" }
        return cabinet.isEmpty ? "Your cabinet is empty" : "Nothing here yet"
    }

    private var emptyDescription: LocalizedStringKey {
        if viewModel.isFiltering { return "Other recipes match, but they need a swap or another bottle." }
        return cabinet.isEmpty
            ? "Add what's on your shelves and the drinks you can make show up here."
            : "Add a bottle or two, or look through everything."
    }
}
