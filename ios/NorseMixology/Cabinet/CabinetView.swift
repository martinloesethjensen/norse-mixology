import SwiftUI
import NorseMixologyCore

/// The Cabinet tab: what you own, as shelves, and what to buy. The bar at the
/// bottom says what the shelves make right now.
struct CabinetView: View {
    /// Opens Recipes on what can be made.
    let onSeeRecipes: () -> Void

    @Environment(TaxonomyStore.self) private var taxonomyStore
    @Environment(RecipeBrowserViewModel.self) private var browser
    @Environment(CabinetViewModel.self) private var viewModel
    @Environment(ShoppingListViewModel.self) private var shopping
    @Environment(BackupViewModel.self) private var backup
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isPresentingAddSheet = false
    @State private var isPresentingPantry = false
    @State private var detailItem: CabinetItem?
    @State private var pantry = PantryStore.load()
    @State private var filter = ShelfFilter.all
    @State private var markedCount = 0
    /// Remembered across launches.
    @SceneStorage("cabinet.segment") private var segmentRaw = CabinetSegment.cabinet.rawValue

    private enum CabinetSegment: String {
        case cabinet, shopping
    }

    private enum ShelfFilter: CaseIterable {
        case all, bottles, mixers, fresh, garnish, runningLow

        var title: LocalizedStringKey {
            switch self {
            case .all: return "All"
            case .bottles: return "Bottles"
            case .mixers: return "Mixers"
            case .fresh: return "Fresh"
            case .garnish: return "Garnish"
            case .runningLow: return "Running low"
            }
        }

        func includes(_ item: CabinetItem) -> Bool {
            let shelf = CabinetShelf(category: item.category)
            switch self {
            case .all: return true
            case .bottles: return [.spirits, .liqueurs, .wine].contains(shelf)
            case .mixers: return shelf == .mixers
            case .fresh: return shelf == .fresh
            case .garnish: return shelf == .garnish
            case .runningLow: return item.isRunningLow
            }
        }
    }

    private var segment: Binding<CabinetSegment> {
        Binding(
            get: { CabinetSegment(rawValue: segmentRaw) ?? .cabinet },
            set: { segmentRaw = $0.rawValue }
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                SegmentBar(segments: [
                    .init(value: .cabinet, title: "Shelves", count: viewModel.items.count),
                    .init(value: .shopping, title: "Shopping list", count: shopping.items.count),
                ], selection: segment)
                    .padding(.horizontal, DesignTokens.gutter)
                    .padding(.vertical, 6)

                switch segment.wrappedValue {
                case .cabinet:
                    if viewModel.isEmpty { emptyState } else { shelves }
                case .shopping:
                    ShoppingListView()
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .dsScreenBackground()
            .navigationTitle("Cabinet")
            .toolbar {
                if segment.wrappedValue == .cabinet {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add to cabinet", systemImage: "plus") { isPresentingAddSheet = true }
                    }
                }
            }
        }
        .onAppear {
            pantry = PantryStore.load()
            viewModel.refresh()
            // Keeps the segment's count honest if a bottle reached the cabinet another way.
            shopping.pruneOwned(cabinetStyleIds: Set(viewModel.items.map(\.ingredientStyleId)))
        }
        // A restore can add staples while this tab stays in front.
        .onChange(of: backup.state.restoreResult) { pantry = PantryStore.load() }
        .onChange(of: Set(viewModel.items.map(\.ingredientStyleId))) { _, owned in
            shopping.pruneOwned(cabinetStyleIds: owned)
        }
        .sheet(item: $detailItem) { item in
            IngredientDetailView(title: item.displayName, subtitle: item.brand == nil ? item.family : item.style, profile: item.flavorProfile)
        }
        .sheet(isPresented: $isPresentingPantry, onDismiss: {
            pantry = PantryStore.load()
            browser.refresh(cabinet: viewModel.items, taxonomyStore: taxonomyStore)
        }) {
            PantrySheet()
        }
        .sheet(isPresented: $isPresentingAddSheet) {
            AddIngredientView(cabinetViewModel: viewModel, taxonomyStore: taxonomyStore)
        }
        .sensoryFeedback(.selection, trigger: markedCount)
    }

    // MARK: - Shelves

    private var shelves: some View {
        let visible = viewModel.shelves
            .map { (shelf: $0.shelf, items: $0.items.filter(filter.includes)) }
            .filter { !$0.items.isEmpty }

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                filterRow

                if visible.isEmpty {
                    Text(filter == .runningLow
                         ? "Nothing is running low. Touch and hold a tile to mark it."
                         : "Nothing on this shelf yet.")
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, DesignTokens.gutter)
                }

                ForEach(visible, id: \.shelf) { group in
                    shelf(group.shelf, group.items)
                        .padding(.horizontal, DesignTokens.gutter)
                }

                if filter == .all {
                    pantryStrip
                        .padding(.horizontal, DesignTokens.gutter)
                    HStack(spacing: 8) {
                        Circle().fill(DesignTokens.runningLow).frame(width: 8, height: 8)
                        Text("Running low · touch and hold a tile to mark it")
                            .dsText(.caption)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                    .padding(.horizontal, DesignTokens.gutter)
                }
            }
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) { makesBar }
    }

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ShelfFilter.allCases, id: \.self) { option in
                    FilterChip(title: Text(option.title), isOn: option == filter) {
                        withAnimation(.easeOut(duration: 0.18)) { filter = option }
                    }
                }
            }
            .padding(.horizontal, DesignTokens.gutter)
        }
    }

    private func shelf(_ shelf: CabinetShelf, _ items: [CabinetItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: "\(shelf.displayName) · \(items.count)")
                .dsText(.overline)
                .foregroundStyle(DesignTokens.textSecondary)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 10) {
                ForEach(items) { item in
                    Button { detailItem = item } label: { ShelfTile(item: item) }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(item.isRunningLow ? "Not running low" : "Running low",
                                   systemImage: item.isRunningLow ? "checkmark.circle" : "circle.bottomhalf.filled") {
                                withAnimation { viewModel.toggleRunningLow(item) }
                                markedCount += 1
                            }
                            Button("Remove from cabinet", systemImage: "trash", role: .destructive) {
                                withAnimation(reduceMotion ? nil : .default) { viewModel.remove(item) }
                            }
                        }
                        .accessibilityHint("Shows the full flavour profile")
                }
            }
        }
    }

    // MARK: - Pantry

    private var pantryStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Pantry · always in stock")
                    .dsText(.overline)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(pantry.isEmpty ? "Set up" : "Edit") { isPresentingPantry = true }
                    .dsText(.body)
                    .foregroundStyle(DesignTokens.accent)
                    .buttonStyle(.plain)
            }
            if !pantry.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(PantryStaple.allCases.filter(pantry.contains)) { staple in
                        Text(verbatim: staple.displayName)
                            .dsText(.caption)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(DesignTokens.surface))
                    }
                }
            }
            Text("Recipes count these as yours without filling your shelves.")
                .dsText(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
        }
        .padding(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(DesignTokens.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }

    // MARK: - What the shelves make

    private var makesBar: some View {
        let ready = browser.availability.exact.count
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your shelves make \(ready)")
                    .dsText(.heading)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: ready)
                if let hint = makesHint {
                    Text(verbatim: hint)
                        .dsText(.caption)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            Button(action: onSeeRecipes) {
                Text("See them")
                    .dsText(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(DesignTokens.onAccent)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DesignTokens.accent))
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(DesignTokens.surfaceRaised))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(DesignTokens.border, lineWidth: 1))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    /// "+9 with a swap · Campari adds 6"
    private var makesHint: String? {
        var parts: [String] = []
        let swaps = browser.availability.swaps.count
        if swaps > 0 { parts.append(String(localized: "+\(swaps) with a swap")) }
        if let next = browser.buyNext(listedStyleIds: [], limit: 1).first, next.readyNow > 0 {
            parts.append(String(localized: "\(next.style.name) adds \(next.readyNow)"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - Empty

    private var emptyState: some View {
        ContentUnavailableView {
            Label {
                Text("Your cabinet is empty")
            } icon: {
                FloatingIcon(systemName: "cabinet")
            }
        } description: {
            Text("Add your bottles, mixers and fruit to see what you can make.")
        } actions: {
            VStack(spacing: 12) {
                Button("Add to cabinet") { isPresentingAddSheet = true }
                    .buttonStyle(.dsPrimary)
                    .frame(maxWidth: 280)
                // Pantry staples never show in the cabinet, so point to them from here.
                Button("Sugar, eggs, soda water? Set up your pantry") { isPresentingPantry = true }
                    .dsText(.body)
                    .foregroundStyle(DesignTokens.accent)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 44)
            }
        }
    }
}
