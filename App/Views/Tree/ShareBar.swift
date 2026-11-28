import SwiftUI

/// A folder's share of its parent, as a bar and a percentage.
struct ShareBar: View {
    let share: Double
    /// Colour of the filled part; the accent colour when `nil`.
    var color: Color?

    var body: some View {
        HStack(spacing: 6) {
            Rectangle()
                .fill(.quaternary)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(.tint)
                        .scaleEffect(x: min(max(share, 0), 1), y: 1, anchor: .leading)
                        .tint(color)
                }
                .frame(height: Design.barHeight)
                .clipShape(.capsule)
            Text(share, format: .percent.precision(.fractionLength(0)))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 38, alignment: .trailing)
        }
        .accessibilityElement()
        .accessibilityLabel("Share of parent")
        .accessibilityValue(Text(share, format: .percent.precision(.fractionLength(0))))
    }
}
