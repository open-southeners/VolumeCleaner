import SwiftUI

/// The name column: indentation, disclosure control, icon, name and badges.
struct TreeNameCell: View {
    /// Passed in, not read from the environment: table cells are hosted
    /// apart from the table and do not reliably inherit it.
    let model: AppModel
    let row: TreeRow
    let session: ScanSession

    private var isSynthetic: Bool { row.node == nil }

    var body: some View {
        HStack(spacing: 5) {
            if row.isLoading {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 14)
            } else {
                Button(action: toggle) {
                    if row.isExpanded {
                        Label("Collapse", systemImage: "chevron.right")
                    } else {
                        Label("Expand", systemImage: "chevron.right")
                    }
                }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .rotationEffect(row.isExpanded ? .degrees(90) : .zero)
                    .frame(width: 14)
                    .opacity(row.isExpandable ? 1 : 0)
                    .disabled(!row.isExpandable)
            }
            Image(systemName: row.symbolName)
                .foregroundStyle(row.node?.isDirectory == true ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .tint(row.ecosystem?.color)
                .frame(width: 18)
                .accessibilityHidden(true)
            Text(row.name)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(isSynthetic ? .secondary : .primary)
                .italic(isSynthetic)
            if !row.managers.isEmpty {
                ProjectDots(managers: row.managers)
            }
            if let marker = row.marker {
                TreeTag(text: marker.name, color: marker.ecosystem?.color, help: String(localized: "Known cleanup location: \(marker.summary)"))
            } else if let ecosystem = row.node?.rebuildable {
                TreeTag(
                    text: ecosystem.name, color: ecosystem.color,
                    help: String(localized: "Dependencies or build output. The project's package manager or build tool can recreate it.")
                )
            }
            if let tips = session.tipsByPath[row.path], row.node != nil {
                let titles = tips.map(\.title).joined(separator: "\n")
                Button("Show tip", systemImage: "lightbulb", action: showTip)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .help(titles)
                    .accessibilityLabel("Show tip: \(tips.map(\.title).joined(separator: ", "))")
            }
            if let keptBy = row.keptBy {
                Text("kept by cleanup")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .help("Cleaning \(keptBy.name) never removes this.")
            }
            if let note = row.note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
        .padding(.leading, Double(row.depth) * Design.treeIndent)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func toggle() {
        session.toggle(row.id)
    }

    private func showTip() {
        guard let tip = session.tipsByPath[row.path]?.first else { return }
        model.showTips(TipReference(rootPath: session.rootPath, tipID: tip.id))
    }
}
