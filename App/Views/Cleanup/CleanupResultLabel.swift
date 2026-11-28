import SwiftUI
import VolumeCleanerCore

/// Outcome of the last cleanup of a location, with the details on demand.
struct CleanupResultLabel: View {
    let report: CleanupReport
    @State private var isShowingDetails = false

    var body: some View {
        HStack(spacing: 8) {
            Label {
                Text("Freed \(report.freedBytes.formatted(.byteCount(style: .file)))\(report.succeeded ? "" : ", with problems")")
            } icon: {
                Image(systemName: report.succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(report.succeeded ? .green : .orange)
            }
            Button("Details", action: showDetails)
                .buttonStyle(.link)
                .popover(isPresented: $isShowingDetails, arrowEdge: .bottom) {
                    if report.targetID == ProjectDependencies.id {
                        ProjectCleanupReportSummary(report: report)
                    } else {
                        CleanupReportDetails(report: report)
                    }
                }
        }
        .font(.callout)
    }

    private func showDetails() {
        isShowingDetails = true
    }
}
