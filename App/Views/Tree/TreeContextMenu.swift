import SwiftUI

struct TreeContextMenu: View {
    /// Passed in: a context menu is hosted apart from the view it belongs to.
    let model: AppModel
    let session: ScanSession
    let ids: Set<TreeRow.ID>
    let askToTrash: (Set<TreeRow.ID>) -> Void

    /// Real files and folders among the clicked rows.
    private var rows: [TreeRow] {
        session.rows.filter { ids.contains($0.id) && $0.node != nil }
    }

    var body: some View {
        let rows = rows
        if !rows.isEmpty {
            Button("Show in Finder", systemImage: "finder", action: showInFinder)
            Button("Copy Path", systemImage: "doc.on.doc", action: copyPath)
            if rows.count == 1, rows[0].marker != nil {
                Button("Show Cleanup Options", systemImage: "sparkles", action: showCleanup)
            }
            if rows.contains(where: { $0.depth > 0 }) {
                Divider()
                Button("Move to Trash…", systemImage: "trash", role: .destructive, action: trash)
            }
        }
    }

    private func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting(rows.map { URL(fileURLWithPath: $0.path) })
    }

    private func copyPath() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(rows.map(\.path).joined(separator: "\n"), forType: .string)
    }

    private func showCleanup() {
        model.selection = .cleanup
    }

    private func trash() {
        askToTrash(Set(rows.map(\.id)))
    }
}
