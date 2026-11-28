/// Accumulates the contents of one directory while it is being scanned, then
/// freezes them into a `FileNode`.
struct DirectoryBuilder {
    let name: String
    /// Depth inside the current walk; lets the scanner match a "leave" event to
    /// the directory it belongs to.
    let level: Int
    var flags: FileNode.Flags
    /// Project files seen directly inside; decides `managers` and which
    /// subdirectories are rebuildable.
    var markers: ProjectMarkers = []
    var rebuildable: Ecosystem?
    /// Whether projects are looked for in here; not inside rebuildable folders,
    /// where nested packages are dependencies rather than projects.
    var detectsProjects = true
    private var size: Int64
    private var fileCount = 0
    private var modified: Int64
    /// Newest file modification, leaving out rebuildable subfolders.
    private(set) var sourcesModified: Int64 = 0
    private var children: [FileNode] = []
    private var unlistedFileCount = 0
    private var unlistedFileSize: Int64 = 0

    init(name: String, stat: EntryStat, level: Int = 0, flags: FileNode.Flags = []) {
        self.name = name
        self.level = level
        self.flags = flags
        size = stat.allocated
        modified = stat.modified
    }

    /// Bytes added so far; used for progress reporting.
    var accumulatedSize: Int64 { size }

    /// The ecosystem a subdirectory called `name` gets as a rebuildable folder.
    func rebuildableEcosystem(ofChild name: String) -> Ecosystem? {
        detectsProjects ? ProjectRules.rebuildableEcosystem(folder: name, besides: markers) : nil
    }

    mutating func addFile(name: @autoclosure () -> String, stat: EntryStat, size fileSize: Int64, listedFrom threshold: Int64) {
        size += fileSize
        fileCount += 1
        modified = max(modified, stat.modified)
        sourcesModified = max(sourcesModified, stat.modified)
        if fileSize >= threshold {
            children.append(FileNode(name: name(), kind: stat.kind, size: fileSize, fileCount: 1, modified: stat.modified))
        } else {
            unlistedFileCount += 1
            unlistedFileSize += fileSize
        }
    }

    /// - Parameter sourcesModified: the child's own `sourcesModified` as its
    ///   builder knew it, which the node only keeps for projects.
    mutating func addChild(_ node: FileNode, sourcesModified childSources: Int64) {
        size += node.size
        fileCount += node.fileCount
        modified = max(modified, node.modified)
        if node.rebuildable == nil {
            sourcesModified = max(sourcesModified, childSources)
        }
        children.append(node)
    }

    /// - Parameter keepDetail: `true` for the root of a scan, which always
    ///   keeps its contents however small it is.
    func build(options: ScanOptions, keepDetail: Bool = false) -> FileNode {
        var flags = flags
        let managers = markers.managers
        let sources = managers.isEmpty ? 0 : sourcesModified
        let hasContents = !children.isEmpty || unlistedFileCount > 0
        if !keepDetail, hasContents, size < options.minimumDetailedDirectorySize {
            flags.insert(.detailOmitted)
            return FileNode(
                name: name, kind: .directory, size: size, fileCount: fileCount, modified: modified, flags: flags,
                managers: managers, rebuildable: rebuildable, sourcesModified: sources
            )
        }
        return FileNode(
            name: name,
            kind: .directory,
            size: size,
            fileCount: fileCount,
            modified: modified,
            children: children.sorted(by: FileNode.bySizeDescending),
            unlistedFileCount: unlistedFileCount,
            unlistedFileSize: unlistedFileSize,
            flags: flags,
            managers: managers,
            rebuildable: rebuildable,
            sourcesModified: sources
        )
    }
}
