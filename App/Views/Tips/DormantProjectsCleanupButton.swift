import SwiftUI
import VolumeCleanerCore

/// Offers the conservative "Project dependencies" cleanup from the tip about
/// dormant projects. That cleanup has its own, usually shorter, limit, so the
/// wording says which projects it takes.
struct DormantProjectsCleanupButton: View {
    @Environment(AppModel.self) private var model
    @State private var request: CleanupRequest?

    var body: some View {
        let cleanup = model.cleanup
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button("Clean Up…", systemImage: "sparkles", action: ask)
                .disabled(cleanup.projectTarget == nil || cleanup.running[ProjectDependencies.id] != nil)
            Text("Empties the dependency and build folders of every scanned project unchanged for \(cleanup.unusedDays) days, the unused limit of Caches & Tools, rather than the \(model.tipSettings.dormantDays) days this tip uses. The next step lists the projects before anything is deleted.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(item: $request, content: CleanupConfirmationSheet.init)
    }

    private func ask() {
        guard let target = model.cleanup.projectTarget else { return }
        request = CleanupRequest(target: target, mode: .conservative)
    }
}
