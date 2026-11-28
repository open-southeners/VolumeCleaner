/// The projects and rebuildable folders of a scanned tree. Built from the
/// marks the scanner left on the nodes; reads no files.
public struct ProjectIndex: Sendable {
    /// Biggest rebuildable size first.
    public let projects: [DetectedProject]
    /// Combined size of every rebuildable folder in the tree, per ecosystem.
    public let rebuildableSizeByEcosystem: [Ecosystem: Int64]

    /// - Parameter rootPath: where `root` is on disk. A scan names its root by
    ///   that path, but a root placed in another tree may have been renamed.
    public init(root: FileNode, rootPath: String) {
        var projects: [DetectedProject] = []
        var sizes: [Ecosystem: Int64] = [:]

        func visit(_ node: FileNode, path: String) {
            if let ecosystem = node.rebuildable {
                // Nothing inside a rebuildable folder is a project.
                sizes[ecosystem, default: 0] += node.size
                return
            }
            if node.isProject {
                let folders = node.children
                    .compactMap { child in
                        child.rebuildable.map {
                            RebuildableFolder(
                                path: PathUtilities.join(path, child.name), name: child.name, ecosystem: $0,
                                size: child.size, fileCount: child.fileCount
                            )
                        }
                    }
                    .sorted { $0.size != $1.size ? $0.size > $1.size : $0.name < $1.name }
                projects.append(DetectedProject(
                    path: path, managers: node.managers.members, ecosystems: node.managers.ecosystems,
                    rebuildable: folders, rebuildableSize: folders.reduce(0) { $0 + $1.size },
                    size: node.size, sourcesModified: node.sourcesModified
                ))
            }
            for child in node.children where child.isDirectory {
                visit(child, path: PathUtilities.join(path, child.name))
            }
        }

        visit(root, path: rootPath)
        self.projects = projects.sorted {
            if $0.rebuildableSize != $1.rebuildableSize { return $0.rebuildableSize > $1.rebuildableSize }
            if $0.size != $1.size { return $0.size > $1.size }
            return $0.path < $1.path
        }
        rebuildableSizeByEcosystem = sizes
    }
}
