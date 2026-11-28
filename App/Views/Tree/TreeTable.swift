import SwiftUI

/// The size tree: heaviest entries first at every level.
struct TreeTable: View {
    @Environment(AppModel.self) private var model
    @Bindable var session: ScanSession
    @State private var trashCandidates = Set<TreeRow.ID>()
    @State private var isConfirmingTrash = false

    var body: some View {
        ScrollViewReader { proxy in
            table
                .onAppear {
                    scrollToTarget(proxy)
                }
                .onChange(of: session.scrollTarget) {
                    scrollToTarget(proxy)
                }
        }
    }

    private var table: some View {
        Table(session.rows, selection: $session.selection) {
            TableColumn("Name") { row in
                TreeNameCell(model: model, row: row, session: session)
            }
            .width(min: 240, ideal: 460)

            TableColumn("Size") { row in
                Text(row.size, format: .byteCount(style: .file))
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 70, ideal: 90, max: 130)

            TableColumn("Of Parent") { row in
                ShareBar(share: row.share, color: row.ecosystem?.color ?? row.inheritedEcosystem?.color.opacity(0.6))
            }
            .width(min: 90, ideal: 130, max: 200)

            TableColumn("Files") { row in
                Text(row.fileCount, format: .number)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 60, ideal: 80, max: 110)

            TableColumn("Last Modified") { row in
                if let modified = row.modified {
                    Text(modified, format: .dateTime.day().month().year())
                        .foregroundStyle(.secondary)
                }
            }
            .width(min: 90, ideal: 110, max: 150)
        }
        .contextMenu(forSelectionType: TreeRow.ID.self) { ids in
            TreeContextMenu(model: model, session: session, ids: ids, askToTrash: askToTrash)
        } primaryAction: { ids in
            ids.forEach(session.toggle)
        }
        .onKeyPress(.rightArrow) {
            session.setExpanded(true, ids: session.selection)
            return .handled
        }
        .onKeyPress(.leftArrow) {
            session.setExpanded(false, ids: session.selection)
            return .handled
        }
        .confirmationDialog(
            "Move \(trashCandidates.count == 1 ? "this item" : "\(trashCandidates.count) items") to the Trash?",
            isPresented: $isConfirmingTrash
        ) {
            Button("Move to Trash", role: .destructive, action: moveToTrash)
        } message: {
            Text("You can put them back from the Trash until it is emptied.")
        }
        .alert("Some items could not be moved to the Trash", isPresented: $session.trashError.isPresent) {
        } message: {
            Text(session.trashError ?? "")
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ScanStatusBar(session: session)
        }
    }

    /// Brings the row `reveal(_:)` selected into view, once the table has
    /// laid out the rows that lead to it.
    private func scrollToTarget(_ proxy: ScrollViewProxy) {
        guard let target = session.scrollTarget else { return }
        Task {
            await Task.yield()
            proxy.scrollTo(target, anchor: .center)
            session.scrollTarget = nil
        }
    }

    private func askToTrash(_ ids: Set<TreeRow.ID>) {
        trashCandidates = ids
        isConfirmingTrash = true
    }

    private func moveToTrash() {
        session.moveToTrash(trashCandidates)
        trashCandidates = []
    }
}
