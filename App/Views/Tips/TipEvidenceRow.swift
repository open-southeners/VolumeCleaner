import SwiftUI
import VolumeCleanerCore

/// One file or folder a tip is based on, with ways to see it.
struct TipEvidenceRow: View {
    @Environment(AppModel.self) private var model
    let evidence: TipEvidence
    let session: ScanSession

    /// The shortest of the full path, the path from the scanned location and
    /// the path from the home folder.
    private var displayPath: String {
        let path = evidence.path
        var candidates = [path]
        let home = NSHomeDirectory()
        if path == home || path.hasPrefix(home + "/") {
            candidates.append("~" + path.dropFirst(home.count))
        }
        let root = session.rootPath
        if root != "/", path.hasPrefix(root + "/") {
            candidates.append(String(path.dropFirst(root.count + 1)))
        }
        return candidates.min { $0.count < $1.count } ?? path
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(displayPath)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(evidence.path)
            Spacer(minLength: 8)
            Text(evidence.size, format: .byteCount(style: .file))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button("Show in Tree", systemImage: "list.bullet.indent", action: showInTree)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Show in the tree of \(session.title)")
        }
        .font(.callout)
        .contextMenu {
            Button("Show in Tree", systemImage: "list.bullet.indent", action: showInTree)
            Button("Show in Finder", systemImage: "finder", action: showInFinder)
            Button("Copy Path", systemImage: "doc.on.doc", action: copyPath)
        }
        .accessibilityAction(named: "Show in Finder", showInFinder)
    }

    private func showInTree() {
        model.showInTree(evidence.path, in: session)
    }

    private func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: evidence.path)])
    }

    private func copyPath() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(evidence.path, forType: .string)
    }
}
