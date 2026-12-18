import Foundation
import VolumeCleanerCore

/// One visible line of the size tree. The tree is flattened into rows so the
/// table only ever deals with what is expanded, however large the scan is.
struct TreeRow: Identifiable {
    enum Kind {
        case node(FileNode)
        /// Stands for the small files of a folder that are not listed one by one.
        case unlistedFiles
        /// Stands for the entries of a folder beyond the ones shown so far.
        case moreItems
    }

    /// The entry's path; synthetic rows append a suffix to their folder's path.
    let id: String
    let kind: Kind
    let name: String
    /// For synthetic rows, the folder they belong to.
    let path: String
    let depth: Int
    let size: Int64
    /// Fraction of the parent's size.
    let share: Double
    let fileCount: Int
    let modified: Date?
    let isExpanded: Bool
    let isLoading: Bool
    /// Set when this folder is a known cleanup location.
    let marker: CleanupTarget?
    /// The ecosystem of the rebuildable folder or known location this row is
    /// inside, if any.
    let inheritedEcosystem: Ecosystem?
    /// Set when cleaning this known location's parent always leaves it in place.
    let keptBy: CleanupTarget?

    /// Set when this folder is itself a rebuildable folder or a known location
    /// of an ecosystem.
    var ecosystem: Ecosystem? {
        node?.rebuildable ?? marker?.ecosystem
    }

    var isRebuildable: Bool {
        node?.rebuildable != nil
    }

    /// Package managers of a project folder; empty for anything else.
    var managers: PackageManagerSet {
        node?.managers ?? []
    }

    var node: FileNode? {
        if case .node(let node) = kind { node } else { nil }
    }

    var isExpandable: Bool {
        guard let node, node.isDirectory else { return false }
        return !node.children.isEmpty || node.unlistedFileCount > 0 || node.flags.contains(.detailOmitted)
    }

    /// Why the size may be incomplete, if it is.
    var note: String? {
        guard let flags = node?.flags else { return nil }
        if flags.contains(.mountPoint) { return String(localized: "other volume") }
        if flags.contains(.excluded) { return String(localized: "counted elsewhere") }
        if flags.contains(.dataless) { return String(localized: "in iCloud") }
        if flags.contains(.unreadable) { return String(localized: "no access") }
        return nil
    }

    var symbolName: String {
        guard let node else {
            return "doc.on.doc"
        }
        if node.flags.contains(.unreadable) { return "lock.fill" }
        if node.flags.contains(.dataless) { return "icloud" }
        if node.flags.contains(.mountPoint) { return "externaldrive" }
        return switch node.kind {
        case .directory: depth == 0 ? "internaldrive" : "folder.fill"
        case .file: "doc"
        case .symlink: "arrow.up.right.square"
        case .other: "questionmark.square"
        }
    }
}
