import SwiftUI
import VolumeCleanerCore

/// The projects a project-dependencies cleanup empties, biggest first, with
/// what goes from each and when its own files last changed.
struct ProjectCleanupList: View {
    let candidates: [ProjectCleanupCandidate]

    private var total: Int64 {
        candidates.reduce(0) { $0 + $1.size }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if candidates.isEmpty {
                Text("No project qualifies, so nothing would be removed.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(candidates) { candidate in
                            ProjectCleanupListRow(candidate: candidate)
                        }
                    }
                    .padding(.trailing, 12)
                }
                .frame(maxHeight: 280)
                Divider()
                LabeledContent {
                    Text(total, format: .byteCount(style: .file))
                        .monospacedDigit()
                        .bold()
                } label: {
                    Text("\(candidates.count.formatted()) projects, as last scanned")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
    }
}
