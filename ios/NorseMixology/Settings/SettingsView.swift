import SwiftUI
import SwiftData
import NorseMixologyCore

/// The Settings tab: shows the saved taste profile read-only and offers
/// "Retake Quiz", which presents `TasteOnboardingView` as a sheet.
/// Cancelling the sheet leaves the stored profile untouched; completing it
/// overwrites the profile shown here. Also holds the pantry staples, which
/// recipes treat as always in stock (Pantry Staples spec §3). The Backup section
/// saves everything the user has made to a `.nmbackup` file and restores from one.
struct SettingsView: View {
    @State private var profile = TasteProfileStore.load()
    @State private var isRetakingQuiz = false
    @State private var pantry = PantryStore.load()
    @AppStorage(VolumeUnit.storageKey) private var volumeUnit: VolumeUnit = .ml

    var body: some View {
        NavigationStack {
            Form {
                Section("Your Taste") {
                    VStack(alignment: .leading, spacing: 8) {
                        TasteLinesView(profile: profile)
                        Text(captionText)
                            .dsText(.body)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                    .listRowBackground(DesignTokens.surface)
                }

                Section {
                    Button("Retake Quiz") { isRetakingQuiz = true }
                        .listRowBackground(DesignTokens.surface)
                }

                Section {
                    ForEach(PantryStaple.allCases) { staple in
                        Toggle(staple.displayName, isOn: pantryBinding(for: staple))
                            .tint(DesignTokens.accent)
                            .listRowBackground(DesignTokens.surface)
                    }
                } header: {
                    Text("Pantry")
                } footer: {
                    Text("Recipes treat these as always in stock. They stay out of your cabinet and are never suggested to buy.")
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.textSecondary)
                }

                Section {
                    Picker("Measurements", selection: $volumeUnit) {
                        Text("Millilitres (ml)").tag(VolumeUnit.ml)
                        Text("Ounces (oz)").tag(VolumeUnit.oz)
                    }
                    .tint(DesignTokens.accent)
                    .listRowBackground(DesignTokens.surface)
                } header: {
                    Text("Recipes")
                } footer: {
                    Text("Ounces are rounded to the nearest bar measure, so 22 ml shows as ¾ oz.")
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.textSecondary)
                }

                BackupSection()
            }
            .scrollContentBackground(.hidden)
            .dsScreenBackground()
            .navigationTitle("Settings")
        }
        .onAppear {
            profile = TasteProfileStore.load()
            pantry = PantryStore.load()
        }
        .sheet(isPresented: $isRetakingQuiz) {
            TasteOnboardingView(isPresentedAsRetake: true) { updated in
                profile = updated
                isRetakingQuiz = false
            }
        }
    }

    /// Saves on every change; the Recipes and Shopping list screens re-match when they next appear.
    private func pantryBinding(for staple: PantryStaple) -> Binding<Bool> {
        Binding(
            get: { pantry.contains(staple) },
            set: { isOn in
                if isOn { pantry.insert(staple) } else { pantry.remove(staple) }
                PantryStore.save(pantry)
            }
        )
    }

    private var captionText: LocalizedStringKey {
        if !profile.hasCompletedOnboarding { return "You haven't taken the taste quiz yet." }
        return TasteRanking.isActive(profile) ? "Based on your taste quiz answers." : "No preference yet. Retake the quiz to set yours."
    }
}

#Preview {
    if let container = try? ModelContainer(
        for: CabinetItem.self, FavouriteRecipe.self, ShoppingItem.self, RecipeTake.self, RecipePhoto.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    ) {
        SettingsView()
            .environment(BackupViewModel(container: container, appVersion: "preview"))
    } else {
        Text("Couldn't create the preview data container")
    }
}
