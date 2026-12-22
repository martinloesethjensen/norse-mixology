import SwiftUI
import NorseMixologyCore

/// One bottle, can or fruit on a shelf. An amber dot means it is running low.
struct ShelfTile: View {
    let item: CabinetItem

    var body: some View {
        VStack(spacing: 4) {
            ShelfArtView(art: ShelfArt(category: item.category, family: item.family))
                .frame(width: 34, height: 40)
            Spacer(minLength: 0)
            Text(verbatim: item.displayName)
                .dsText(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(DesignTokens.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
            Text(verbatim: item.brand == nil ? item.family : item.style)
                .font(.caption2)
                .foregroundStyle(DesignTokens.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 116)
        .background(RoundedRectangle(cornerRadius: DesignTokens.Radius.medium, style: .continuous).fill(DesignTokens.surface))
        .overlay(alignment: .topTrailing) {
            if item.isRunningLow {
                Circle()
                    .fill(DesignTokens.runningLow)
                    .frame(width: 8, height: 8)
                    .padding(9)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(item.isRunningLow ? Text("Running low") : Text(verbatim: ""))
    }
}
