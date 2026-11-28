import SwiftUI

/// The ecosystems found in the scan, with the space each takes in rebuildable
/// folders and known caches. Doubles as the legend of the tree's colours and
/// as a filter.
struct EcosystemFilterBar: View {
    let session: ScanSession

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(session.ecosystemTotals) { total in
                    EcosystemChip(total: total, session: session)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.never)
        .background(.bar)
    }
}
