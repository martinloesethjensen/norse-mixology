import SwiftUI
import NorseMixologyCore

/// One answer in the taste quiz: a glass, the flavour, and two drinks that taste
/// like it. Turns oxblood with a brass edge when chosen.
struct ThisOrThatCard: View {
    let option: TasteQuizQuestion.Option
    let isChosen: Bool
    let onChoose: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.large, style: .continuous)
        Button(action: onChoose) {
            HStack(spacing: 16) {
                GlassArt(glass: option.glass, tint: option.tint,
                         lineColor: isChosen ? DesignTokens.heroLine : DesignTokens.accent, lineWidth: 2.4)
                    .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: option.title)
                        .dsText(.title)
                        .foregroundStyle(isChosen ? DesignTokens.onHero : DesignTokens.textPrimary)
                    Text(verbatim: option.examples)
                        .dsText(.body)
                        .foregroundStyle(isChosen ? DesignTokens.onHeroSecondary : DesignTokens.textSecondary)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
            .background(shape.fill(isChosen ? DesignTokens.hero : DesignTokens.surface))
            .overlay(shape.strokeBorder(isChosen ? DesignTokens.heroLine : DesignTokens.border, lineWidth: isChosen ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
