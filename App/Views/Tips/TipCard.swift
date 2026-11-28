import SwiftUI
import VolumeCleanerCore

/// One tip: what it is about, what to do, where it comes from.
struct TipCard: View {
    let tip: Tip
    let session: ScanSession

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                TipHeader(tip: tip)
                Text(AttributedString(inlineMarkdown: tip.detail))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if let snippet = tip.snippet {
                    TipSnippetView(snippet: snippet)
                }
                if !tip.caveats.isEmpty {
                    TipCaveats(caveats: tip.caveats)
                }
                TipEvidenceList(tip: tip, session: session)
                if tip.id == DormantProjectsRule().id {
                    DormantProjectsCleanupButton()
                }
                if let learnMore = tip.learnMore, let url = URL(string: learnMore) {
                    Link(destination: url) {
                        Label("Learn more", systemImage: "arrow.up.right.square")
                    }
                    .help(learnMore)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }
}
