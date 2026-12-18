import SwiftUI

/// A tip's caveats, folded away until asked for.
struct TipCaveats: View {
    let caveats: [String]

    var body: some View {
        DisclosureGroup("Good to know") {
            VStack(alignment: .leading, spacing: 6) {
                // Caveats have no identity of their own and never change order.
                ForEach(caveats.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "•")
                            .accessibilityHidden(true)
                        Text(AttributedString(inlineMarkdown: caveats[index]))
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
    }
}
