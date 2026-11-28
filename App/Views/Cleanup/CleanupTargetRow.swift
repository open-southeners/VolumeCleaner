import SwiftUI
import VolumeCleanerCore

struct CleanupTargetRow: View {
    @Environment(AppModel.self) private var model
    let target: CleanupTarget
    @Binding var request: CleanupRequest?

    var body: some View {
        let status = model.cleanup.statuses[target.id]
        let runningMode = model.cleanup.running[target.id]

        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(target.name)
                    .font(.headline)
                Text(target.summary)
                    .foregroundStyle(.secondary)
                if target.id == ProjectDependencies.id {
                    ProjectSourcesNote()
                } else {
                    Text(target.paths.joined(separator: "  ·  "))
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if let report = model.cleanup.reports[target.id] {
                    CleanupResultLabel(report: report)
                }
            }
            Spacer()
            if let status {
                if status.isPresent {
                    LabeledContent("On disk") {
                        Text(status.totalSize, format: .byteCount(style: .file))
                            .font(.title3)
                            .monospacedDigit()
                    }
                    .labeledContentStyle(.stacked)
                    .frame(minWidth: 96, alignment: .leading)
                    if runningMode != nil {
                        ProgressView("Cleaning…")
                            .controlSize(.small)
                            .frame(minWidth: 220)
                    } else {
                        CleanupModeButton(target: target, mode: .conservative, estimate: status.conservative, request: $request)
                        CleanupModeButton(target: target, mode: .full, estimate: status.full, request: $request)
                    }
                } else {
                    Text("Not found")
                        .foregroundStyle(.secondary)
                }
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.vertical, 6)
    }
}
