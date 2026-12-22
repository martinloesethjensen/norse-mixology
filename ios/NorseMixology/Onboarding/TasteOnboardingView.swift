import SwiftUI
import NorseMixologyCore

/// The five-question "this or that" taste quiz. Used both as the full-screen
/// first run (nothing to cancel back to) and as a sheet from Settings
/// (`isPresentedAsRetake`, adds Cancel). Nothing is saved until Skip or the last
/// answer, so closing the sheet halfway leaves the stored taste as it was.
struct TasteOnboardingView: View {
    var isPresentedAsRetake: Bool = false
    var onComplete: (UserTasteProfile) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var profile = UserTasteProfile()
    @State private var currentIndex = 0
    /// Lit for a moment before the next question, so the tap is seen to land.
    @State private var chosen: TasteQuizQuestion.Option.ID?

    private let questions = TasteQuizQuestion.all
    /// On first run the pantry step follows as the last one.
    private var stepCount: Int { questions.count + (isPresentedAsRetake ? 0 : 1) }

    var body: some View {
        let question = questions[currentIndex]
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                if currentIndex > 0 {
                    Button { goBack() } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .frame(minWidth: 30, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .accessibilityLabel("Previous question")
                }
                progressBar
                Button(isPresentedAsRetake ? "Cancel" : "Skip") {
                    if isPresentedAsRetake { dismiss() } else { skip() }
                }
                .buttonStyle(.plain)
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
                .frame(minHeight: 44)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Your taste · \(currentIndex + 1) of \(stepCount)")
                    .dsText(.overline)
                    .foregroundStyle(DesignTokens.accent)
                Text("Which would you rather sip?")
                    .dsText(.display)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("No wrong answers. We use this to sort recipes for you.")
                    .dsText(.body)
                    .foregroundStyle(DesignTokens.textSecondary)
            }

            VStack(spacing: 12) {
                ThisOrThatCard(option: question.high, isChosen: chosen == question.high.id) { choose(question.high, value: 0.85) }
                HStack(spacing: 12) {
                    Rectangle().fill(DesignTokens.border).frame(height: 1)
                    Text("or").dsText(.caption).foregroundStyle(DesignTokens.textSecondary)
                    Rectangle().fill(DesignTokens.border).frame(height: 1)
                }
                ThisOrThatCard(option: question.low, isChosen: chosen == question.low.id) { choose(question.low, value: 0.15) }
            }
            .id(question.id)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))

            Button("I like both") { answer(0.5) }
                .buttonStyle(.plain)
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(.horizontal, DesignTokens.gutter)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dsScreenBackground()
        .allowsHitTesting(chosen == nil)
        .sensoryFeedback(.selection, trigger: chosen) { _, new in new != nil }
    }

    private var progressBar: some View {
        HStack(spacing: 4) {
            ForEach(0..<stepCount, id: \.self) { step in
                Capsule()
                    .fill(step <= currentIndex ? DesignTokens.accent : DesignTokens.border)
                    .frame(height: 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Question \(currentIndex + 1) of \(stepCount)")
    }

    private func choose(_ option: TasteQuizQuestion.Option, value: Double) {
        withAnimation(.easeOut(duration: 0.12)) { chosen = option.id }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            answer(value)
        }
    }

    private func answer(_ value: Double) {
        profile[keyPath: questions[currentIndex].axis.tasteKeyPath] = value
        if currentIndex < questions.count - 1 {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                chosen = nil
                currentIndex += 1
            }
        } else {
            profile.hasCompletedOnboarding = true
            TasteProfileStore.save(profile)
            onComplete(profile)
        }
    }

    private func goBack() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { currentIndex -= 1 }
    }

    private func skip() {
        let skippedProfile = UserTasteProfile(hasCompletedOnboarding: true)
        TasteProfileStore.save(skippedProfile)
        onComplete(skippedProfile)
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
                            Text("Your pantry · 6 of 6")
                                .dsText(.overline)
                                .foregroundStyle(DesignTokens.accent)
                            Text("What's usually in your kitchen?")
                                .dsText(.display)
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
