import SwiftUI
import NorseMixologyCore

/// The animated 5-question "this-or-that" onboarding quiz. Used both as the
/// full-screen first-run flow (`isPresentedAsRetake: false`, no Cancel
/// button — there is nothing to cancel back to on a fresh install) and as a
/// sheet from Settings' "Retake Quiz" (`isPresentedAsRetake: true`, adds a
/// Cancel button). Swiping the sheet away mid-quiz also leaves the stored
/// profile untouched, since nothing is saved until Skip or the final answer.
struct TasteOnboardingView: View {
    var isPresentedAsRetake: Bool = false
    var onComplete: (UserTasteProfile) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var profile = UserTasteProfile()
    @State private var currentIndex = 0
    @State private var showCelebration = false
    /// Which edge the current card should exit toward, set right before
    /// `currentIndex` advances so the removal transition continues in the
    /// direction the user actually swiped rather than always sliding left.
    @State private var exitEdge: Edge = .leading

    private let questions = TasteQuizQuestion.all

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topTrailing) {
                DesignTokens.background.ignoresSafeArea()

                VStack(spacing: 24) {
                    if !showCelebration {
                        progressHeader
                    }
                    Spacer()
                    if showCelebration {
                        celebration
                    } else {
                        ThisOrThatCard(question: questions[currentIndex], onChoose: answer)
                            .id(questions[currentIndex].id)
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .bottom).combined(with: .opacity),
                                    removal: .move(edge: exitEdge).combined(with: .opacity)
                                )
                            )
                    }
                    Spacer()
                }
                .padding(24)

                if !showCelebration {
                    Button("Skip") { skip() }
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .padding(16)
                        .accessibilityHint("Skips the taste quiz and uses a neutral profile")
                }
            }
            .toolbar {
                if isPresentedAsRetake {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        }
    }

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(currentIndex + 1) of \(questions.count)")
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
            ProgressView(value: Double(currentIndex), total: Double(questions.count))
                .tint(DesignTokens.accent)
        }
        .accessibilityElement(children: .combine)
    }

    /// Built so the two pieces animate independently via SwiftUI's insertion
    /// transitions (driven by the `withAnimation` spring in `answer()` when
    /// `showCelebration` flips to true) rather than a shared property
    /// binding — this is also the localized spot to swap in a real Lottie
    /// animation later without restructuring the rest of the flow.
    private var celebration: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(DesignTokens.accent)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            Text("You're all set!")
                .dsText(.heading)
                .foregroundStyle(DesignTokens.textPrimary)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("You're all set!")
        .onTapGesture { finish() }
        .task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            finish()
        }
    }

    private func answer(_ choice: ThisOrThatCard.Choice) {
        exitEdge = choice == .left ? .leading : .trailing
        profile[keyPath: questions[currentIndex].axis] = choice == .left ? 0.85 : 0.15
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            if currentIndex < questions.count - 1 {
                currentIndex += 1
            } else {
                profile.hasCompletedOnboarding = true
                showCelebration = true
            }
        }
    }

    private func skip() {
        let skippedProfile = UserTasteProfile(hasCompletedOnboarding: true)
        TasteProfileStore.save(skippedProfile)
        onComplete(skippedProfile)
    }

    private func finish() {
        TasteProfileStore.save(profile)
        onComplete(profile)
    }
}

/// First-run step after the taste quiz (Pantry Staples spec §3, part 2):
/// "What's usually in your kitchen?" with sugar, soda water and citrus
/// pre-selected. Continue saves the choice; Skip leaves the pantry as it was.
struct PantryOnboardingView: View {
    var onFinish: () -> Void

    @State private var pantry: Set<PantryStaple> = {
        let saved = PantryStore.load()
        return saved.isEmpty ? PantryStaple.onboardingDefaults : saved
    }()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Form {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("What's usually in your kitchen?")
                                .dsText(.heading)
                                .foregroundStyle(DesignTokens.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            Text("Recipes treat these as always in stock, so sours and fizzes show up as makeable. You can change this later in Settings.")
                                .dsText(.body)
                                .foregroundStyle(DesignTokens.textSecondary)
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))
                    }
                    Section {
                        PantryChecklist(selection: $pantry)
                    }
                }
                .scrollContentBackground(.hidden)

                Button("Continue") {
                    PantryStore.save(pantry)
                    onFinish()
                }
                .buttonStyle(.dsPrimary)
                .padding(24)
            }
            .dsScreenBackground()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Skip") { onFinish() }
                        .foregroundStyle(DesignTokens.textSecondary)
                        .accessibilityHint("Leaves your pantry empty. You can set it up in Settings.")
                }
            }
        }
    }
}

#Preview {
    TasteOnboardingView { _ in }
}
