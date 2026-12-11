import SwiftUI
import NorseMixologyCore

/// One ingredient line on the recipe detail screen, showing whether the
/// cabinet covers it. Substituted rows expand inline to show the note.
struct IngredientRowView: View {
    let name: String
    let ingredient: RecipeIngredient
    let status: AvailabilityStatus
    let substitute: SubstitutionDetail?
    /// Set only for a missing *required* ingredient: shows a trailing "I have it" button that adds it to the cabinet in one tap.
    var onAdd: (() -> Void)? = nil
    /// Opens the brand confirmation instead; offered from the "I have it" button's long-press menu.
    var onAddWithBrand: (() -> Void)? = nil
    /// Set only for a missing *required* ingredient: toggles it on the shopping list.
    var onAddToList: (() -> Void)? = nil
    var isListed = false
    /// The recipe screen's "Makes" stepper; amounts are multiplied by it.
    var servings = 1
    /// Owned only through the pantry: shows a house and "Pantry" instead of the cabinet tick.
    var isPantry = false
    /// "1:1 sugar and hot water…", shown under pantry-made styles whether owned or not.
    var pantryTip: String? = nil

    @AppStorage(VolumeUnit.storageKey) private var volumeUnit: VolumeUnit = .ml
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isExpanded = false
    @ScaledMetric(relativeTo: .headline) private var iconWidth: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let substitute {
            Button {
                if reduceMotion {
                    isExpanded.toggle()
                } else {
                    withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                }
            } label: {
                rowContent(substitute: substitute)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded ? "Hides the substitution note" : "Shows the substitution note")
        } else if onAdd != nil || onAddToList != nil {
            if dynamicTypeSize.isAccessibilitySize {
                // Large text: keep the name readable and put the buttons underneath.
                VStack(alignment: .leading, spacing: 4) {
                    rowContent(substitute: nil)
                    HStack(spacing: 4) { actionButtons }
                        .padding(.leading, iconWidth + 12)
                }
            } else {
                HStack(alignment: .top, spacing: 4) {
                    rowContent(substitute: nil)
                    actionButtons
                }
            }
        } else {
            rowContent(substitute: nil)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        if let onAdd {
            Button(action: onAdd) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(DesignTokens.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                if let onAddWithBrand {
                    Button("Add with brand…", systemImage: "tag", action: onAddWithBrand)
                }
            }
            .accessibilityLabel(Text("I have \(name)"))
            .accessibilityHint(Text("Adds it to your cabinet. Touch and hold for more options."))
        }
        if let onAddToList {
            Button(action: onAddToList) {
                Image(systemName: isListed ? "cart.fill" : "cart.badge.plus")
                    .font(.title3)
                    .foregroundStyle(isListed ? DesignTokens.accent : DesignTokens.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isListed ? Text("Remove \(name) from shopping list") : Text("Add \(name) to shopping list"))
        }
    }

    private func rowContent(substitute: SubstitutionDetail?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isPantry ? "house.fill" : status.symbolName)
                    .foregroundStyle(status.color)
                    .frame(width: iconWidth)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 3) {
                    Text(name)
                        .dsText(.heading)
                        .foregroundStyle(status == .unavailable ? DesignTokens.textSecondary : DesignTokens.textPrimary)

                    Text(detailLine)
                        .dsText(.body)
                        .foregroundStyle(DesignTokens.textSecondary)

                    if let pantryTip {
                        Text(pantryTip)
                            .dsText(.body)
                            .italic()
                            .foregroundStyle(DesignTokens.textSecondary)
                    }

                    if let substitute {
                        Text("Using \(substitute.substitute.name)")
                            .dsText(.body)
                            .foregroundStyle(DesignTokens.matchSubstituted)
                    }
                }

                Spacer(minLength: 8)

                if substitute != nil {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(DesignTokens.textSecondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .padding(.top, 3)
                }
            }

            if let substitute, isExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    Text(substitute.note)
                    if let ratioHint = substitute.ratioHint {
                        Text(ratioHint)
                    }
                }
                .dsText(.body)
                .foregroundStyle(DesignTokens.textSecondary)
                .padding(.leading, iconWidth + 12)
                .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityStatus)
    }

    /// "60ml, freshly squeezed · optional" (or "2 oz, …", scaled for the batch)
    private var detailLine: String {
        var parts = [AmountFormatter.display(ingredient, servings: servings, volume: volumeUnit)]
        if let preparation = ingredient.preparation, !preparation.isEmpty {
            parts.append(preparation)
        }
        var line = parts.joined(separator: ", ")
        if ingredient.isOptional { line += " · optional" }
        if isPantry { line += " · Pantry" }
        return line
    }

    private var accessibilityStatus: String {
        switch status {
        case .exact: return isPantry ? "In your pantry" : "In your cabinet"
        case .substituted: return "Substituted"
        case .unavailable: return "Not in your cabinet"
        }
    }
}
