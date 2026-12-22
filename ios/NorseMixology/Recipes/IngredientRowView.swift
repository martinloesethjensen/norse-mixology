import SwiftUI
import NorseMixologyCore

/// One ingredient line: amount, name, and on the right whether you have it.
/// The amount reads first because that is what you look for while pouring.
struct IngredientRowView: View {
    enum Coverage: Equatable {
        case have
        /// `source` is the staple it comes from ("Sugar"); nil when it is the staple itself.
        case pantry(source: String?)
        case swap(SubstitutionDetail)
        /// Optional or a garnish, and not owned.
        case optional
        case missing
    }

    let name: String
    let ingredient: RecipeIngredient
    let coverage: Coverage
    /// The recipe screen's "Makes" stepper; amounts are multiplied by it.
    var servings = 1
    /// "1:1 sugar and hot water…", for pantry-made styles.
    var pantryTip: String?
    /// The three below are used only by a missing row.
    var isListed = false
    var onAdd: () -> Void = {}
    var onAddWithBrand: () -> Void = {}
    var onToggleListed: () -> Void = {}

    @AppStorage(VolumeUnit.storageKey) private var volumeUnit: VolumeUnit = .ml
    @ScaledMetric(relativeTo: .subheadline) private var amountWidth: CGFloat = 70

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(verbatim: AmountFormatter.display(ingredient, servings: servings, volume: volumeUnit))
                .dsText(.body)
                .fontWeight(.semibold)
                .foregroundStyle(DesignTokens.accent)
                .contentTransition(.numericText())
                .frame(width: amountWidth, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: displayName)
                    .dsText(.body)
                    .foregroundStyle(coverage == .missing ? DesignTokens.missing : DesignTokens.textPrimary)
                if let subtitle {
                    Text(verbatim: subtitle)
                        .dsText(.caption)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing
        }
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.surfaceRaised).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }

    /// A swap names what goes in the glass; the subtitle says what it replaces.
    private var displayName: String {
        if case .swap(let substitution) = coverage { return substitution.substitute.name }
        return name
    }

    private var subtitle: String? {
        var parts: [String] = []
        if case .swap(let substitution) = coverage {
            parts.append(String(localized: "instead of \(substitution.required.name)"))
        }
        if let preparation = ingredient.preparation, !preparation.isEmpty { parts.append(preparation) }
        if let pantryTip {
            parts.append(pantryTip)
        } else if case .pantry(let source?) = coverage {
            parts.append(String(localized: "from \(source)"))
        }
        if isListed, coverage == .missing { parts.append(String(localized: "on your list")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var trailing: some View {
        switch coverage {
        case .have:
            status("Have", DesignTokens.ready)
        case .swap:
            status("Swap", DesignTokens.swap)
        case .pantry:
            quiet("Pantry")
        case .optional:
            quiet("Optional")
        case .missing:
            Button(action: onAdd) {
                Text("I have it")
                    .dsText(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .overlay(Capsule().strokeBorder(DesignTokens.border, lineWidth: 1))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Add with brand…", systemImage: "tag", action: onAddWithBrand)
                Button(isListed ? "Remove from shopping list" : "Add to shopping list",
                       systemImage: isListed ? "cart.badge.minus" : "cart.badge.plus", action: onToggleListed)
            }
            .accessibilityHint("Adds it to your cabinet. Touch and hold for more options.")
        }
    }

    private func status(_ title: LocalizedStringKey, _ color: Color) -> some View {
        HStack(spacing: 6) {
            StatusDot(color: color)
            Text(title).dsText(.caption)
        }
        .foregroundStyle(color)
    }

    private func quiet(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .dsText(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
    }
}
