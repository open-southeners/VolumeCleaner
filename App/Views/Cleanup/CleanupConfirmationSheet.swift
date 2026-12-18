import SwiftUI
import VolumeCleanerCore

/// Spells out what a cleanup will run and delete before anything happens.
struct CleanupConfirmationSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let request: CleanupRequest

    private var title: String {
        let name = request.target.name
        return switch request.mode {
        case .full: String(localized: "Fully clean \(name)?")
        case .conservative: String(localized: "Clean unused data of \(name)?")
        }
    }

    private var plan: CleanupPlan? {
        request.target.plan(for: request.mode)
    }

    /// The project entry deletes hundreds of folders: it lists projects
    /// rather than one line per step.
    private var isProjectCleanup: Bool {
        request.target.id == ProjectDependencies.id
    }

    var body: some View {
        let estimate = model.cleanup.statuses[request.target.id]?.estimate(for: request.mode)
        let steps = isProjectCleanup ? [] : plan.map(CleanupEngine(context: model.cleanup.context).describe) ?? []

        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title2)
                .bold()
            Text(plan?.effect ?? "")
                .fixedSize(horizontal: false, vertical: true)

            if isProjectCleanup {
                GroupBox("Folders emptied in these projects") {
                    ProjectCleanupList(candidates: model.cleanup.projectCandidates(for: request.mode))
                }
                Text("Folders that stopped being part of a project since the scan are skipped.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                GroupBox("What will happen") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(steps, id: \.self) { step in
                            Text(step)
                                .font(.callout.monospaced())
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }
            }

            LabeledContent("Expected to free") {
                if let bytes = estimate?.bytes {
                    Text(bytes, format: .byteCount(style: .file))
                        .bold()
                } else {
                    Text("Known only after it runs")
                }
            }
            Text("This deletes files permanently; they do not go to the Trash.")
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("Clean", action: confirm)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: isProjectCleanup ? 620 : 540)
    }

    private func cancel() {
        dismiss()
    }

    private func confirm() {
        dismiss()
        Task {
            await model.clean(request.target, mode: request.mode)
        }
    }
}
