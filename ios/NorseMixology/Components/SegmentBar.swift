import SwiftUI

/// The two or three views of one screen, each with how much it holds ("Ready 23").
struct SegmentBar<Value: Hashable>: View {
    struct Segment: Identifiable {
        let value: Value
        let title: LocalizedStringKey
        var count: Int?

        var id: Value { value }
    }

    let segments: [Segment]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 4) {
            ForEach(segments) { segment in
                button(segment)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DesignTokens.surface))
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func button(_ segment: Segment) -> some View {
        let isSelected = segment.value == selection
        return Button {
            withAnimation(.easeOut(duration: 0.18)) { selection = segment.value }
        } label: {
            HStack(spacing: 5) {
                Text(segment.title)
                if let count = segment.count {
                    Text(count, format: .number)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
            .dsText(.body)
            .fontWeight(isSelected ? .semibold : .regular)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(isSelected ? DesignTokens.textPrimary : DesignTokens.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? DesignTokens.surfaceRaised : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A filter chip: brass when it is on, a hairline outline when it is off.
struct FilterChip: View {
    let title: Text
    var systemImage: String?
    let isOn: Bool
    /// Active recipe filters show a cross, because tapping them takes them away.
    var showsRemove = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                title
                if isOn && showsRemove {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                }
            }
            .dsText(.body)
            .fontWeight(isOn ? .semibold : .regular)
            .foregroundStyle(isOn ? DesignTokens.onAccent : DesignTokens.textSecondary)
            .padding(.horizontal, 13)
            .frame(minHeight: 34)
            .background(Capsule().fill(isOn ? DesignTokens.accent : Color.clear))
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : DesignTokens.border, lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
