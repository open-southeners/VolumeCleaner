#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

public enum ScanError: Error, Equatable {
    case cannotAccess(path: String)
}

/// Measures a directory tree and returns it as `FileNode`s, biggest first.
///
/// Sizes are allocated bytes (what the files really occupy), hard-linked files
/// are counted once, and other volumes mounted inside the tree are left out.
public struct DiskScanner: Sendable {
    public var options: ScanOptions

    public init(options: ScanOptions = ScanOptions()) {
        self.options = options
    }

    /// Scans `path`. Cancelling the calling task stops the scan with
    /// `CancellationError`.
    public func scan(_ path: String, progress: ScanProgress? = nil) async throws -> FileNode {
        let root = PathUtilities.resolve(path)
        guard let stat = EntryStat.of(root) else { throw ScanError.cannotAccess(path: path) }
        guard stat.kind == .directory else {
            return FileNode(name: root, kind: stat.kind, size: stat.allocated, fileCount: 1, modified: stat.modified)
        }
        let context = Context(options: options, device: stat.device, progress: progress)
        let placement = Self.placement(of: root)
        return try await scanLevel(
            path: root, name: root, stat: stat, depth: 0,
            rebuildable: placement.rebuildable, detectsProjects: placement.detectsProjects, context: context
        ).node
    }

    /// A scanned directory, with the newest modification of its sources, which
    /// its parent needs but the node keeps only for projects.
    private typealias Scanned = (node: FileNode, sourcesModified: Int64)

    /// Where the root of a scan sits: whether it is itself a rebuildable folder
    /// or lies inside one. Its ancestors are not scanned, so the folders next
    /// to the candidates are checked for the markers that validate them.
    private static func placement(of root: String) -> (rebuildable: Ecosystem?, detectsProjects: Bool) {
        let components = root.split(separator: "/").map(String.init)
        for index in components.indices.reversed() where ProjectRules.isRebuildableName(components[index]) {
            let candidate = "/" + components[...index].joined(separator: "/")
            guard let ecosystem = ProjectRules.rebuildableEcosystem(at: candidate) else { continue }
            return (index == components.count - 1 ? ecosystem : nil, false)
        }
        return (nil, true)
    }

    // MARK: - Shared state of one scan

    private final class Context: Sendable {
        let options: ScanOptions
        let device: UInt64
        let progress: ScanProgress?
        let longestExcludedPath: Int
        private let seenLinks = Locked(Set<FileIdentity>())

        init(options: ScanOptions, device: UInt64, progress: ScanProgress?) {
            self.options = options
            self.device = device
            self.progress = progress
            longestExcludedPath = options.excludedPaths.map(\.utf8.count).max() ?? 0
        }

        /// Why a directory should not be descended into, if at all.
        func skipReason(path: @autoclosure () -> String, pathLength: Int, stat: EntryStat) -> FileNode.Flags? {
            if stat.device != device { return .mountPoint }
            if pathLength <= longestExcludedPath, options.excludedPaths.contains(path()) { return .excluded }
            return nil
        }

        /// Size to charge for a file: zero when it is another name of a file
        /// that was already counted.
        func chargeableSize(of stat: EntryStat) -> Int64 {
            guard stat.linkCount > 1, stat.kind == .file else { return stat.allocated }
            let identity = FileIdentity(device: stat.device, inode: stat.inode)
            let isFirst = seenLinks.withLock { $0.insert(identity).inserted }
            return isFirst ? stat.allocated : 0
        }
    }

    // MARK: - Parallel upper levels

    /// Lists one directory and scans its subdirectories concurrently. Used for
    /// the first `parallelDepth` levels, where the big branches split off.
    private func scanLevel(
        path: String, name: String, stat: EntryStat, depth: Int,
        rebuildable: Ecosystem?, detectsProjects: Bool, context: Context
    ) async throws -> Scanned {
        try Task.checkCancellation()

        var builder = DirectoryBuilder(name: name, stat: stat)
        builder.rebuildable = rebuildable
        builder.detectsProjects = detectsProjects
        guard let entries = Self.list(path) else {
            builder.flags.insert(stat.isDataless ? .dataless : .unreadable)
            return (builder.build(options: context.options, keepDetail: depth == 0), 0)
        }

        if detectsProjects {
            for entry in entries {
                builder.markers.formUnion(ProjectRules.markers(name: entry.name, isDirectory: entry.stat.kind == .directory))
            }
        }

        var subdirectories: [(name: String, path: String, stat: EntryStat, rebuildable: Ecosystem?)] = []
        for entry in entries {
            guard entry.stat.kind == .directory else {
                builder.addFile(
                    name: entry.name,
                    stat: entry.stat,
                    size: context.chargeableSize(of: entry.stat),
                    listedFrom: context.options.minimumListedFileSize
                )
                continue
            }
            let childPath = PathUtilities.join(path, entry.name)
            let childRebuildable = builder.rebuildableEcosystem(ofChild: entry.name)
            if let reason = context.skipReason(path: childPath, pathLength: childPath.utf8.count, stat: entry.stat) {
                var skipped = DirectoryBuilder(name: entry.name, stat: entry.stat, flags: reason)
                skipped.rebuildable = childRebuildable
                builder.addChild(skipped.build(options: context.options), sourcesModified: 0)
            } else {
                subdirectories.append((entry.name, childPath, entry.stat, childRebuildable))
            }
        }
        context.progress?.add(entries: entries.count, bytes: builder.accumulatedSize, path: path)

        let goesParallel = depth + 1 < context.options.parallelDepth
        try await withThrowingTaskGroup(of: Scanned.self) { group in
            for directory in subdirectories {
                let childDetects = detectsProjects && directory.rebuildable == nil
                group.addTask {
                    if goesParallel {
                        try await scanLevel(
                            path: directory.path, name: directory.name, stat: directory.stat, depth: depth + 1,
                            rebuildable: directory.rebuildable, detectsProjects: childDetects, context: context
                        )
                    } else {
                        try Self.scanSubtree(
                            path: directory.path, name: directory.name,
                            rebuildable: directory.rebuildable, detectsProjects: childDetects, context: context
                        )
                    }
                }
            }
            for try await child in group {
                builder.addChild(child.node, sourcesModified: child.sourcesModified)
            }
        }
        return (builder.build(options: context.options, keepDetail: depth == 0), builder.sourcesModified)
    }

    /// Names and attributes of the entries directly inside `path`, or `nil`
    /// when the directory cannot be opened.
    private static func list(_ path: String) -> [(name: String, stat: EntryStat)]? {
        PathUtilities.withoutMaterializingCloudFiles {
            guard let directory = opendir(path) else { return nil }
            defer { closedir(directory) }

            var entries: [(name: String, stat: EntryStat)] = []
            while let entry = readdir(directory) {
                let name = withUnsafePointer(to: &entry.pointee.d_name) {
                    String(cString: UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self))
                }
                if name == "." || name == ".." { continue }
                if let stat = EntryStat.of(PathUtilities.join(path, name)) {
                    entries.append((name, stat))
                }
            }
            return entries
        }
    }

    // MARK: - Serial subtrees

    /// Scans a whole subtree on the calling thread.
    private static func scanSubtree(
        path: String, name: String, rebuildable: Ecosystem?, detectsProjects: Bool, context: Context
    ) throws -> Scanned {
        try PathUtilities.withoutMaterializingCloudFiles {
            guard let walker = FileTreeWalker(root: path) else {
                let stat = EntryStat.of(path)
                let node = FileNode(
                    name: name, kind: .directory, size: stat?.allocated ?? 0, fileCount: 0,
                    modified: stat?.modified ?? 0, flags: .unreadable, rebuildable: rebuildable
                )
                return (node, 0)
            }

            let options = context.options
            var stack: [DirectoryBuilder] = []
            var result: Scanned?
            var pendingEntries = 0
            var pendingBytes: Int64 = 0

            func finish(_ builder: DirectoryBuilder) {
                let node = builder.build(options: options)
                if stack.isEmpty {
                    result = (node, builder.sourcesModified)
                } else {
                    stack[stack.count - 1].addChild(node, sourcesModified: builder.sourcesModified)
                }
            }

            /// Publishes the counters gathered since the last report. Also the
            /// place cancellation is noticed: often enough to stop promptly,
            /// rare enough to cost nothing.
            func report(_ path: String?) throws {
                try Task.checkCancellation()
                context.progress?.add(entries: pendingEntries, bytes: pendingBytes, path: path)
                pendingEntries = 0
                pendingBytes = 0
            }

            while let entry = walker.next() {
                switch entry.visit {
                case .enterDirectory:
                    guard let stat = entry.stat else { continue }
                    let level = entry.level
                    var builder = DirectoryBuilder(name: level == 0 ? name : entry.name, stat: stat, level: level)
                    if let parent = stack.last {
                        builder.rebuildable = parent.rebuildableEcosystem(ofChild: builder.name)
                        builder.detectsProjects = parent.detectsProjects && builder.rebuildable == nil
                    } else {
                        builder.rebuildable = rebuildable
                        builder.detectsProjects = detectsProjects
                    }
                    if level > 0, let reason = context.skipReason(path: entry.path, pathLength: entry.pathLength, stat: stat) {
                        builder.flags.insert(reason)
                        walker.skipContents(of: entry)
                    } else if builder.detectsProjects {
                        builder.markers = walker.projectMarkersOfCurrentDirectory()
                    }
                    stack.append(builder)
                    pendingEntries += 1
                    pendingBytes += stat.allocated
                    if pendingEntries >= 2048 { try report(entry.path) }

                case .leaveDirectory:
                    if let builder = stack.popLast() { finish(builder) }

                case .unreadableDirectory:
                    // Arrives instead of "leave" for a directory that was
                    // entered but could not be listed.
                    guard let stat = entry.stat else { continue }
                    var builder: DirectoryBuilder
                    if let last = stack.last, last.level == entry.level {
                        builder = stack.removeLast()
                    } else {
                        builder = DirectoryBuilder(name: entry.level == 0 ? name : entry.name, stat: stat, level: entry.level)
                        builder.rebuildable = stack.last.map { $0.rebuildableEcosystem(ofChild: builder.name) } ?? rebuildable
                    }
                    builder.flags.insert(stat.isDataless ? .dataless : .unreadable)
                    finish(builder)

                case .file:
                    guard let stat = entry.stat else { continue }
                    let size = context.chargeableSize(of: stat)
                    pendingEntries += 1
                    pendingBytes += size
                    if pendingEntries >= 2048 { try report(nil) }
                    if stack.isEmpty {
                        result = (FileNode(name: name, kind: stat.kind, size: size, fileCount: 1, modified: stat.modified), 0)
                    } else {
                        stack[stack.count - 1].addFile(
                            name: entry.name, stat: stat, size: size, listedFrom: options.minimumListedFileSize
                        )
                    }

                case .skipped:
                    continue
                }
            }

            // Only reached with open directories if the walk ended early.
            while let builder = stack.popLast() { finish(builder) }
            context.progress?.add(entries: pendingEntries, bytes: pendingBytes, path: nil)

            return result ?? (FileNode(name: name, kind: .directory, size: 0, fileCount: 0, modified: 0, flags: .unreadable), 0)
        }
    }
}
