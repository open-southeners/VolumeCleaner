import SwiftUI
import VolumeCleanerCore

/// The outcome of a project-dependencies cleanup: how many folders were
/// emptied, and the ones skipped or failed with why, instead of hundreds of
/// lines that all say the same.
struct ProjectCleanupReportSummary: View {
    let report: CleanupReport

    /// Skipped steps by reason, the most common first.
    private var skipped: [(reason: String, steps: [StepOutcome])] {
        Dictionary(grouping: report.steps.filter { $0.status == .skipped }, by: \.detail)
            .map { (reason: $0.key, steps: $0.value) }
            .sorted { $0.steps.count != $1.steps.count ? $0.steps.count > $1.steps.count : $0.reason < $1.reason }
    }

    private var failed: [StepOutcome] {
        report.steps.filter { $0.status == .failed }
    }

    var body: some View {
        let done = report.steps.filter { $0.status == .done }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Label(
                    done == 1 ? "Emptied 1 folder" : "Emptied \(done.formatted()) folders",
                    systemImage: "checkmark.circle"
                )
                ForEach(skipped, id: \.reason) { group in
                    DisclosureGroup {
                        paths(of: group.steps)
                    } label: {
                        Label("Skipped \(group.steps.count.formatted()): \(group.reason)", systemImage: "arrow.uturn.right.circle")
                    }
                }
                if !failed.isEmpty {
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(failed.indices, id: \.self) { index in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(failed[index].description)
                                        .font(.callout.monospaced())
                                    Text(failed[index].detail)
                                        .font(.callout.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .textSelection(.enabled)
                    } label: {
                        Label("Failed \(failed.count.formatted())", systemImage: "xmark.octagon")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .frame(minWidth: 420, idealWidth: 520, maxHeight: 360)
    }

    private func paths(of steps: [StepOutcome]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            // Steps have no identity of their own and never change order.
            ForEach(steps.indices, id: \.self) { index in
                Text(steps[index].description)
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .textSelection(.enabled)
    }
}
