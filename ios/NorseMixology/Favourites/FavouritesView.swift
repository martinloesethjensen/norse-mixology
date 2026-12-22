import SwiftUI
import NorseMixologyCore

/// The Saved tab: recipes you kept, most recent first, each with whether the
/// cabinet makes it today.
struct FavouritesView: View {
    @Environment(FavouritesViewModel.self) private var viewModel
    @Environment(RecipeBrowserViewModel.self) private var browser
    @Environment(TaxonomyStore.self) private var taxonomyStore
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if viewModel.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text("Nothing saved yet")
                        } icon: {
                            FloatingIcon(systemName: "heart")
                        }
                    } description: {
                        Text("Tap the heart on a recipe to keep it here.")
                    }
                } else {
                    savedList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .dsScreenBackground()
            .navigationTitle("Saved")
            .navigationDestination(for: UUID.self) { RecipeScreen(id: $0) }
        }
    }

    private var savedList: some View {
        List {
            ForEach(viewModel.entries(in: taxonomyStore.recipes)) { saved in
                row(saved)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 5, leading: DesignTokens.gutter, bottom: 5, trailing: DesignTokens.gutter))
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            viewModel.remove(saved.favourite)
                        } label: {
                            Label("Remove", systemImage: "heart.slash")
                        }
                    }
            }
        }
        .listStyle(.plain)
        .dsListBackground()
    }

    @ViewBuilder
    private func row(_ saved: FavouriteEntry) -> some View {
        if let entry = browser.entry(for: saved.id) {
            Button {
                path.append(entry.id)
            } label: {
                RecipeCard(entry: entry)
            }
            .buttonStyle(.plain)
        } else {
            // No longer in the catalog: keep the name so it can still be removed.
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: saved.favourite.recipeName)
                    .dsText(.title)
                    .foregroundStyle(DesignTokens.textSecondary)
                Text("This recipe is no longer available")
                    .dsText(.caption)
                    .foregroundStyle(DesignTokens.textSecondary)
            }
            .dsCard()
        }
    }
}
