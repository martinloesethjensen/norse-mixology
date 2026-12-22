import SwiftUI
import NorseMixologyCore

/// The dot in front of a status: filled when makeable, a ring when something is missing.
struct StatusDot: View {
    let color: Color
    var isHollow = false
    var size: CGFloat = 7

    var body: some View {
        Group {
            if isHollow {
                Circle().strokeBorder(color, lineWidth: 1.5)
            } else {
                Circle().fill(color)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// "● Ready", "● Swap 1 · Aperol for Campari", "○ Needs Campari": the same words and colours everywhere.
struct StatusLabel: View {
    let status: RecipeStatus

    var body: some View {
        HStack(spacing: 7) {
            StatusDot(color: status.color, isHollow: status.isHollow)
            Text(verbatim: [status.label, status.detail].compactMap { $0 }.joined(separator: " · "))
                .dsText(.caption)
                .fontWeight(.semibold)
                .lineLimit(1)
        }
        .foregroundStyle(status.color)
    }
}
