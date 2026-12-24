import SwiftUI
import SwiftData
import NorseMixologyCore

enum AppTab: Hashable {
    case tonight, recipes, cabinet, saved
}

/// Root: the taste quiz and pantry step on a fresh install (see
/// `NorseMixologyApp.resolveShowOnboarding`), then the four tabs. Also the one
/// place that re-matches recipes when the catalog loads or the cabinet changes.
struct ContentView: View {
    @State private var selectedTab: AppTab = .tonight
    @State private var recipeBrowserViewModel = RecipeBrowserViewModel()
    @State private var showOnboarding: Bool
    /// First run only: the pantry step follows the taste quiz.
    @State private var showPantryStep = false
    @AppStorage(AppearancePreference.storageKey) private var appearance: AppearancePreference = .auto
    @Environment(TaxonomyStore.self) private var taxonomyStore
    @Environment(CabinetViewModel.self) private var cabinet
    @Environment(BackupViewModel.self) private var backup

    init(showOnboardingInitially: Bool) {
        _showOnboarding = State(initialValue: showOnboardingInitially)
    }

    var body: some View {
        Group {
            if taxonomyStore.isUnavailable {
                ContentUnavailableView(
                    "Catalog unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("The recipe catalog couldn't be loaded. Reinstalling the app will restore it.")
                )
            } else if showOnboarding {
                if showPantryStep {
                    PantryOnboardingView {
                        withAnimation { showOnboarding = false }
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    TasteOnboardingView { _ in
                        withAnimation { showPantryStep = true }
                    }
                }
            } else {
                tabs
            }
        }
        .environment(recipeBrowserViewModel)
        // Set here too: the tab bar doesn't pick up the asset catalog's accent colour.
        .tint(DesignTokens.accent)
        .preferredColorScheme(appearance.colorScheme)
        .onChange(of: taxonomyStore.recipesLoaded, initial: true) { refresh() }
        .onChange(of: cabinet.items.map(\.ingredientStyleId)) { refresh() }
        .onChange(of: showOnboarding) { refresh() }
        .onChange(of: backup.state.restoreResult) { _, result in
            if let result { apply(result) }
        }
    }

    /// A restore can bring the answers the first run is asking for, and changes what matches.
    private func apply(_ result: RestoreResult) {
        if showOnboarding {
            switch OnboardingAfterRestore.after(result, isShowingPantryStep: showPantryStep) {
            case .close: withAnimation { showOnboarding = false }
            case .showPantryStep: withAnimation { showPantryStep = true }
            case .unchanged: break
            }
        }
        if result.tasteProfileRestored || result.pantryAdded > 0 { refresh() }
    }

    private func refresh() {
        guard taxonomyStore.recipesLoaded else { return }
        recipeBrowserViewModel.refresh(cabinet: cabinet.items, taxonomyStore: taxonomyStore)
    }

    private func showRecipes(_ mode: RecipeBrowseState.Mode) {
        recipeBrowserViewModel.clearFilters()
        recipeBrowserViewModel.browseState.mode = mode
        selectedTab = .recipes
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            TonightView(onSeeRecipes: showRecipes, onOpenCabinet: { selectedTab = .cabinet })
                .tabItem { Label("Tonight", image: "TabTonight") }
                .tag(AppTab.tonight)

            RecipeBrowserView()
                .tabItem { Label("Recipes", systemImage: "wineglass") }
                .tag(AppTab.recipes)

            CabinetView(onSeeRecipes: { showRecipes(.ready) })
                .tabItem { Label("Cabinet", systemImage: "cabinet") }
                .tag(AppTab.cabinet)

            FavouritesView()
                .tabItem { Label("Saved", systemImage: "heart") }
                .tag(AppTab.saved)
        }
    }
}

#Preview {
    if let container = try? ModelContainer(
        for: AppSchema.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    ) {
        ContentView(showOnboardingInitially: false)
            .environment(TaxonomyStore())
            .environment(FavouritesViewModel(modelContext: container.mainContext))
            .environment(CabinetViewModel(modelContext: container.mainContext))
            .environment(ShoppingListViewModel(modelContext: container.mainContext))
            .environment(RecipeTakeViewModel(modelContext: container.mainContext))
            .environment(BackupViewModel(container: container, appVersion: "preview"))
            .modelContainer(container)
    } else {
        Text("Couldn't create the preview data container")
    }
}
