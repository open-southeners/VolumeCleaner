/// One entry of a scanned tree. Nodes are immutable: changing the tree (after a
/// cleanup, or when more detail is loaded) produces a new root that shares every
/// untouched subtree with the old one.
public final class FileNode: Sendable {
    public enum Kind: Sendable, Equatable {
        case directory, file, symlink, other
    }

    public struct Flags: OptionSet, Sendable {
        public let rawValue: UInt8
        public init(rawValue: UInt8) { self.rawValue = rawValue }

        /// The directory could not be listed (permissions, privacy protection).
        public static let unreadable = Flags(rawValue: 1 << 0)
        /// Too small to be worth keeping in memory; its contents were measured
        /// but not kept. Scan the directory again with full detail to list them.
        public static let detailOmitted = Flags(rawValue: 1 << 1)
        /// Another volume is mounted here; it is not part of this scan.
        public static let mountPoint = Flags(rawValue: 1 << 2)
        /// A cloud folder whose contents are not downloaded.
        public static let dataless = Flags(rawValue: 1 << 3)
        /// Deliberately skipped by the scan options.
        public static let excluded = Flags(rawValue: 1 << 4)
    }

    // Stored properties are ordered so the small ones share one word: the
    // whole node stays in the same allocation size class.
    public let name: String
    /// Allocated bytes, including everything below a directory.
    public let size: Int64
    /// Number of non-directory entries at or below this node.
    public let fileCount: Int
    /// Unix seconds. For a directory, the newest modification anywhere below it.
    public let modified: Int64
    /// Subdirectories and the larger files, biggest first.
    public let children: [FileNode]
    /// Files directly inside that were too small to list one by one.
    public let unlistedFileCount: Int
    public let unlistedFileSize: Int64
    /// For a project folder, the newest modification (Unix seconds) of any file
    /// in it outside its rebuildable folders: when its sources last changed.
    /// Zero for anything that is not a project.
    public let sourcesModified: Int64
    public let kind: Kind
    public let flags: Flags
    /// Package managers whose files are directly inside this folder; not empty
    /// means the folder is a project.
    public let managers: PackageManagerSet
    /// Set when this folder holds downloaded dependencies or build output its
    /// project's tools can recreate (`node_modules`, `vendor`, `target`…).
    public let rebuildable: Ecosystem?

    public init(
        name: String,
        kind: Kind,
        size: Int64,
        fileCount: Int,
        modified: Int64,
        children: [FileNode] = [],
        unlistedFileCount: Int = 0,
        unlistedFileSize: Int64 = 0,
        flags: Flags = [],
        managers: PackageManagerSet = [],
        rebuildable: Ecosystem? = nil,
        sourcesModified: Int64 = 0
    ) {
        self.name = name
        self.kind = kind
        self.size = size
        self.fileCount = fileCount
        self.modified = modified
        self.children = children
        self.unlistedFileCount = unlistedFileCount
        self.unlistedFileSize = unlistedFileSize
        self.flags = flags
        self.managers = managers
        self.rebuildable = rebuildable
        self.sourcesModified = sourcesModified
    }

    public var isDirectory: Bool { kind == .directory }

    public var isProject: Bool { !managers.isEmpty }

    /// Biggest first; names break ties so the order is stable between scans.
    static func bySizeDescending(_ lhs: FileNode, _ rhs: FileNode) -> Bool {
        lhs.size != rhs.size ? lhs.size > rhs.size : lhs.name < rhs.name
    }

    /// The same node under another name. A scan names its root by full path;
    /// this turns it back into a plain entry when it is placed inside a tree.
    public func renamed(_ newName: String) -> FileNode {
        FileNode(
            name: newName, kind: kind, size: size, fileCount: fileCount, modified: modified, children: children,
            unlistedFileCount: unlistedFileCount, unlistedFileSize: unlistedFileSize, flags: flags,
            managers: managers, rebuildable: rebuildable, sourcesModified: sourcesModified
        )
    }

    public func child(named name: String) -> FileNode? {
        children.first { $0.name == name }
    }

    /// The node reached by following `components` down from this one.
    public func descendant(at components: some Sequence<String>) -> FileNode? {
        var node = self
        for component in components {
            guard let next = node.child(named: component) else { return nil }
            node = next
        }
        return node
    }

    /// A copy of this tree where the node at `components` is swapped for
    /// `replacement` (or removed when `nil`), with sizes and counts of every
    /// ancestor adjusted. Returns `self` unchanged when the path does not exist.
    public func replacingDescendant(at components: ArraySlice<String>, with replacement: FileNode?) -> FileNode {
        guard let first = components.first else { return replacement ?? self }
        guard let index = children.firstIndex(where: { $0.name == first }) else { return self }

        let old = children[index]
        let rest = components.dropFirst()
        let new = rest.isEmpty ? replacement : old.replacingDescendant(at: rest, with: replacement)
        if new === old { return self }

        var newChildren = children
        if let new {
            newChildren[index] = new
        } else {
            newChildren.remove(at: index)
        }
        newChildren.sort(by: FileNode.bySizeDescending)

        return FileNode(
            name: name,
            kind: kind,
            size: size - old.size + (new?.size ?? 0),
            fileCount: fileCount - old.fileCount + (new?.fileCount ?? 0),
            modified: modified,
            children: newChildren,
            unlistedFileCount: unlistedFileCount,
            unlistedFileSize: unlistedFileSize,
            flags: flags,
            managers: managers,
            rebuildable: rebuildable,
            sourcesModified: sourcesModified
        )
    }
}
