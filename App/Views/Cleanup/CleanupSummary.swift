import SwiftUI

/// Totals for both modes and the limit that defines "long unused".
struct CleanupSummary: View {
    @Bindable var cleanup: CleanupModel

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 32) {
            LabeledContent("Conservative") {
                Text(cleanup.reclaimable(.conservative), format: .byteCount(style: .file))
                    .font(.title2)
                    .monospacedDigit()
            }
            .labeledContentStyle(.stacked)
            LabeledContent("Full") {
                Text(cleanup.reclaimable(.full), format: .byteCount(style: .file))
                    .font(.title2)
                    .monospacedDigit()
            }
            .labeledContentStyle(.stacked)
            Spacer()
            Stepper("Unused for \(cleanup.unusedDays) days", value: $cleanup.unusedDays, in: 7...365)
                .help("A conservative clean only removes what has not been used for this long")
        }
        .padding(.vertical, 4)
    }
}
