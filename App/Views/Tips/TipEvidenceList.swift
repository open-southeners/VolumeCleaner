import SwiftUI
import VolumeCleanerCore

/// What a tip is based on, biggest first; long lists start folded.
struct TipEvidenceList: View {
    let tip: Tip
    let session: ScanSession
    @State private var showsAll = false

    private static let initialCount = 5

    private var shown: [TipEvidence] {
        showsAll ? tip.evidence : Array(tip.evidence.prefix(Self.initialCount))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Found in")
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(shown) { evidence in
                TipEvidenceRow(evidence: evidence, session: session)
            }
            if tip.evidence.count > Self.initialCount {
                Button(action: toggle) {
                    if showsAll {
                        Text("Show fewer")
                    } else {
                        Text("Show all \(tip.evidence.count)")
                    }
                }
                    .buttonStyle(.link)
                    .font(.callout)
            }
        }
    }

    private func toggle() {
        showsAll.toggle()
    }
}
