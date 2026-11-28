import SwiftUI

/// A small caption above its value.
struct StackedLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            configuration.label
                .font(.callout)
                .foregroundStyle(.secondary)
            configuration.content
        }
    }
}

extension LabeledContentStyle where Self == StackedLabeledContentStyle {
    static var stacked: StackedLabeledContentStyle { StackedLabeledContentStyle() }
}
