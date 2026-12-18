import SwiftUI
import VolumeCleanerCore

/// Totals for both modes and the limit that defines "long unused".
struct CleanupSummary: View {
    @Bindable var cleanup: CleanupModel

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 32) {
            LabeledContent(CleanupMode.conservative.title) {
                Text(cleanup.reclaimable(.conservative), format: .byteCount(style: .file))
                    .font(.title2)
                    .monospacedDigit()
            }
            .labeledContentStyle(.stacked)
            LabeledContent(CleanupMode.full.title) {
                Text(cleanup.reclaimable(.full), format: .byteCount(style: .file))
                    .font(.title2)
                    .monospacedDigit()
            }
            .labeledContentStyle(.stacked)
            Spacer()
            Stepper("Unused for \(cleanup.unusedDays) days", value: $cleanup.unusedDays, in: 7...365)
                .help("The Unused cleanup only takes what has gone this long without use")
        }
        .padding(.vertical, 4)
    }
}
