import SwiftUI
import NorseMixologyCore

/// "Start mixing": one thing at a time in type you can read from across the
/// counter. First what to put out, then each step. The screen stays awake.
struct MixingView: View {
    struct Ingredient: Identifiable {
        let id: Int
        let name: String
        let amount: String
        /// "wedges", "peel only": without it "3" of a lemon could mean three lemons.
        let preparation: String?
    }

    let recipe: Recipe
    let ingredients: [Ingredient]
    /// The user asked to rate the drink; the host opens "My take" once this closes.
    let onRate: () -> Void

    @Environment(\.dismiss) private var dismiss
    /// 0 is the ingredient list; steps follow; one past the last step is the end.
    @State private var page = 0
    @State private var gathered: Set<Int> = []

    private var lastPage: Int { recipe.steps.count + 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    ForEach(0...lastPage, id: \.self) { index in
                        Capsule()
                            .fill(index <= page ? DesignTokens.accent : DesignTokens.border)
                            .frame(height: 4)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(page) of \(recipe.steps.count)")
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(DesignTokens.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            Text(verbatim: recipe.name)
                .dsText(.overline)
                .foregroundStyle(DesignTokens.accent)

            TabView(selection: $page) {
                gatherPage.tag(0)
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                    stepPage(number: index + 1, text: step).tag(index + 1)
                }
                donePage.tag(lastPage)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            controls
        }
        .padding(.horizontal, DesignTokens.gutter)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dsScreenBackground()
        .sensoryFeedback(.selection, trigger: page)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var gatherPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Put these out")
                    .dsText(.display)
                    .foregroundStyle(DesignTokens.textPrimary)
                VStack(spacing: 0) {
                    ForEach(ingredients) { gatherRow($0) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func gatherRow(_ ingredient: Ingredient) -> some View {
        let isGathered = gathered.contains(ingredient.id)
        return Button {
            if isGathered { gathered.remove(ingredient.id) } else { gathered.insert(ingredient.id) }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isGathered ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isGathered ? DesignTokens.ready : DesignTokens.border)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: ingredient.name)
                        .dsText(.heading)
                        .fontWeight(.regular)
                        .foregroundStyle(DesignTokens.textPrimary)
                    if let preparation = ingredient.preparation {
                        Text(verbatim: preparation)
                            .dsText(.caption)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text(verbatim: ingredient.amount)
                    .dsText(.heading)
                    .foregroundStyle(DesignTokens.accent)
            }
            .opacity(isGathered ? 0.55 : 1)
            .frame(minHeight: 56)
            .overlay(alignment: .bottom) { Rectangle().fill(DesignTokens.surfaceRaised).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isGathered ? .isSelected : [])
    }

    private func stepPage(number: Int, text: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: "\(number)")
                    .dsText(.count)
                    .foregroundStyle(DesignTokens.accent)
                    .accessibilityHidden(true)
                Text(verbatim: text)
                    .font(.title2)
                    .lineSpacing(6)
                    .foregroundStyle(DesignTokens.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var donePage: some View {
        VStack(alignment: .leading, spacing: 12) {
            RuneMark(lineWidth: 4)
                .frame(width: 96, height: 96)
                .padding(.leading, -20)
            Text("Skål!")
                .dsText(.display)
                .foregroundStyle(DesignTokens.textPrimary)
            Text("How was it? Your rating and notes stay with the recipe.")
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var controls: some View {
        if page == lastPage {
            HStack(spacing: 10) {
                Button("Done") { dismiss() }
                    .buttonStyle(DSOutlineButtonStyle(minHeight: 50))
                Button("Rate it") {
                    onRate()
                    dismiss()
                }
                .buttonStyle(.dsPrimary)
            }
        } else {
            HStack(spacing: 10) {
                if page > 0 {
                    Button("Back") { withAnimation { page -= 1 } }
                        .buttonStyle(DSOutlineButtonStyle(minHeight: 50))
                }
                Button(page == 0 ? "First step" : (page == lastPage - 1 ? "Finish" : "Next")) {
                    withAnimation { page += 1 }
                }
                .buttonStyle(.dsPrimary)
            }
        }
    }
}
