import SwiftUI
import VolumeCleanerCore

/// Every step of a finished cleanup with what the tools printed.
struct CleanupReportDetails: View {
    let report: CleanupReport

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // Steps have no identity of their own and never change order.
                ForEach(report.steps.indices, id: \.self) { index in
                    let step = report.steps[index]
                    VStack(alignment: .leading, spacing: 3) {
                        Label(step.description, systemImage: symbol(for: step.status))
                            .font(.callout.monospaced())
                        if !step.detail.isEmpty {
                            Text(step.detail)
                                .font(.callout.monospaced())
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .frame(minWidth: 420, idealWidth: 520, maxHeight: 360)
    }

    private func symbol(for status: StepOutcome.Status) -> String {
        switch status {
        case .done: "checkmark.circle"
        case .skipped: "arrow.uturn.right.circle"
        case .failed: "xmark.octagon"
        case .planned: "circle"
        }
    }
}
