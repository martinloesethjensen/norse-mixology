import SwiftUI
import SwiftData
import NorseMixologyCore

/// Auto follows the system; Dark and Light override it for this app.
enum AppearancePreference: String, CaseIterable {
    case auto, dark, light

    static let storageKey = "appearance"

    var title: LocalizedStringKey {
        switch self {
        case .auto: return "Auto"
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

/// Settings, opened from the gear on Tonight: taste, pantry, display, backup and
/// about. Everything saves as it changes; Tonight re-matches when it reappears.
struct SettingsView: View {
    @Environment(TaxonomyStore.self) private var taxonomyStore
    @Environment(BackupViewModel.self) private var backup

    @State private var profile = TasteProfileStore.load()
    @State private var isRetakingQuiz = false
    @State private var pantry = PantryStore.load()
    @AppStorage(VolumeUnit.storageKey) private var volumeUnit: VolumeUnit = .ml
    @AppStorage(AppearancePreference.storageKey) private var appearance: AppearancePreference = .auto

    var body: some View {
        Form {
            tasteSection
            pantrySection
            displaySection
            BackupSection()
            aboutSection
            signature
        }
        .dsListBackground()
        .navigationTitle("Settings")
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: pantry) { _, updated in PantryStore.save(updated) }
        // A restore writes both behind this screen's back; stale copies would be saved over it.
        // On appear too, for a restore opened from Files while another tab was in front.
        .onChange(of: backup.state.restoreResult) { reloadSaved() }
        .onAppear { reloadSaved() }
        .sheet(isPresented: $isRetakingQuiz) {
            TasteOnboardingView(isPresentedAsRetake: true) { updated in
                profile = updated
                isRetakingQuiz = false
            }
        }
    }

    private func reloadSaved() {
        profile = TasteProfileStore.load()
        pantry = PantryStore.load()
    }

    private var tasteSection: some View {
        Section {
            ForEach(FlavorAxis.allCases, id: \.self) { axis in
                TasteSlider(axis: axis, value: binding(for: axis))
            }
            .listRowBackground(DesignTokens.surface)
            Button("Retake the taste quiz") { isRetakingQuiz = true }
                .foregroundStyle(DesignTokens.accent)
                .listRowBackground(DesignTokens.surface)
        } header: {
            header("Your taste")
        } footer: {
            footer("Drag to fine-tune. Recipes that match sort first.")
        }
    }

    /// Moving a slider is an answer too, so it counts as having told us your taste.
    private func binding(for axis: FlavorAxis) -> Binding<Double> {
        Binding(
            get: { profile[keyPath: axis.tasteKeyPath] },
            set: { value in
                profile[keyPath: axis.tasteKeyPath] = value
                profile.hasCompletedOnboarding = true
                TasteProfileStore.save(profile)
            }
        )
    }

    private var pantrySection: some View {
        Section {
            PantryChecklist(selection: $pantry)
        } header: {
            header("Pantry · always in stock")
        } footer: {
            footer("Recipes treat these as yours. They stay off your shelves and never land on the shopping list.")
        }
    }

    private var displaySection: some View {
        Section {
            LabeledContent("Measurements") {
                Picker("Measurements", selection: $volumeUnit) {
                    Text(verbatim: "ml").tag(VolumeUnit.ml)
                    Text(verbatim: "oz").tag(VolumeUnit.oz)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 120)
            }
            .listRowBackground(DesignTokens.surface)
            LabeledContent("Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppearancePreference.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 190)
            }
            .listRowBackground(DesignTokens.surface)
        } header: {
            header("Display")
        } footer: {
            footer("Ounces are rounded to the nearest bar measure, so 22 ml shows as ¾ oz.")
        }
    }

    private var aboutSection: some View {
        Section {
            LabeledContent {
                Text("\(taxonomyStore.recipes.count) recipes")
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recipe catalog")
                    if let date = taxonomyStore.catalogDate {
                        Text("Updated \(date.formatted(date: .abbreviated, time: .omitted))")
                            .dsText(.caption)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                }
            }
            .listRowBackground(DesignTokens.surface)
            LabeledContent("Version") {
                Text(verbatim: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
            }
            .listRowBackground(DesignTokens.surface)
        } header: {
            header("About")
        }
    }

    private var signature: some View {
        Section {
            VStack(spacing: 2) {
                RuneMark(color: DesignTokens.border, lineWidth: 3)
                    .frame(width: 44, height: 44)
                Text(verbatim: "Norse Mixology · Skål")
                    .dsText(.caption)
                    .foregroundStyle(DesignTokens.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
        }
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .dsText(.overline)
            .foregroundStyle(DesignTokens.textSecondary)
    }

    private func footer(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .dsText(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
    }
}

/// One flavour, from one quiz answer to the other. Near the middle it settles on
/// "No preference", which leaves the flavour out of the sorting.
private struct TasteSlider: View {
    let axis: FlavorAxis
    @Binding var value: Double

    private let neutralZone = 0.44...0.56

    private var word: String {
        if value == 0.5 { return String(localized: "No preference") }
        return value > 0.5 ? axis.highPole : axis.lowPole
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: axis.settingsTitle)
                    .foregroundStyle(DesignTokens.textPrimary)
                Spacer(minLength: 8)
                Text(verbatim: word)
                    .dsText(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(value == 0.5 ? DesignTokens.textSecondary : DesignTokens.accent)
            }
            Slider(value: Binding(
                get: { value },
                set: { value = neutralZone.contains($0) ? 0.5 : $0 }
            ), in: 0...1) {
                Text(verbatim: axis.settingsTitle)
            }
            .tint(DesignTokens.accent)
            .accessibilityValue(word)
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: value == 0.5)
    }
}

/// One toggle per `PantryStaple`, for use inside a `Form` or `List`. Shared by
/// Settings, the onboarding pantry step and the Cabinet's empty state.
struct PantryChecklist: View {
    @Binding var selection: Set<PantryStaple>

    var body: some View {
        ForEach(PantryStaple.allCases) { staple in
            Toggle(isOn: Binding(
                get: { selection.contains(staple) },
                set: { isOn in
                    if isOn { selection.insert(staple) } else { selection.remove(staple) }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: staple.displayName)
                        .foregroundStyle(DesignTokens.textPrimary)
                    if let coverage = staple.coverage {
                        Text(verbatim: coverage)
                            .dsText(.caption)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                }
            }
            // Green because it means the same as on a recipe: you have it.
            .tint(DesignTokens.ready)
            .listRowBackground(DesignTokens.surface)
        }
    }
}

/// The pantry as a sheet, opened from the Cabinet's empty state. Saves on every change.
struct PantrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BackupViewModel.self) private var backup
    @State private var pantry = PantryStore.load()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PantryChecklist(selection: $pantry)
                } footer: {
                    Text("Recipes treat these as yours. They stay off your shelves and never land on the shopping list.")
                        .dsText(.caption)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .dsScreenBackground()
            .navigationTitle("Pantry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: pantry) { _, updated in PantryStore.save(updated) }
            // Or the next toggle saves the old staples over the restored ones.
            .onChange(of: backup.state.restoreResult) { pantry = PantryStore.load() }
        }
    }
}

#Preview {
    if let container = try? ModelContainer(
        for: AppSchema.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    ) {
        NavigationStack { SettingsView() }
            .environment(TaxonomyStore())
            .environment(BackupViewModel(container: container, appVersion: "preview"))
    } else {
        Text("Couldn't create the preview data container")
    }
}
