import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

/// What counts as one thing when deciding whether something is "long unused".
public enum UnusedUnit: Sendable, Equatable {
    /// Every file is judged on its own. Right for caches made of independent
    /// files (downloaded archives, logs).
    case files
    /// Entries `depth` levels below the location are judged and removed as a
    /// whole, using the most recent activity anywhere inside them. Right when a
    /// half-deleted folder would be broken (a build folder, an unpacked package).
    case items(depth: Int)
}

/// Result of measuring a location, and optionally removing what is unused.
public struct SweepResult: Sendable, Equatable {
    /// Everything in the location.
    public var total: Int64 = 0
    /// The part not used since the cutoff.
    public var unused: Int64 = 0
    /// What was actually deleted (always zero when only measuring).
    public var removed: Int64 = 0
    public var failures: [String] = []
}

/// Measures disk usage and removes long-unused content. Measuring and deleting
/// share one walk so an estimate and the cleanup that follows agree on what
/// "unused" means.
public enum DiskUsage {
    /// Allocated bytes at or below `path`; zero when it does not exist.
    public static func size(of path: String) -> Int64 {
        sweep(path, unit: .files, unusedBefore: .min, delete: false).total
    }

    /// Walks `path` and reports its total size and the part not used since
    /// `cutoff` (Unix seconds). With `delete`, removes that part too. The
    /// location itself is never removed, and neither are the entries named in
    /// `kept` at the level `unit` judges (directly inside the location for
    /// `.files`): they count towards the total only.
    ///
    /// "Used" is the latest of a file's access, modification and status-change
    /// times. Access times are only updated lazily by modern file systems, so
    /// this errs towards keeping things.
    public static func sweep(
        _ path: String, unit: UnusedUnit, unusedBefore cutoff: Int64, delete: Bool, except kept: Set<String> = []
    ) -> SweepResult {
        var result = SweepResult()
        let root = PathUtilities.resolve(path)
        guard let walker = FileTreeWalker(root: root) else { return result }

        /// A directory currently being measured as a single item.
        struct Item {
            var level: Int
            var path: String
            var size: Int64
            var newestUse: Int64
            /// Used when the item holds no files to take a date from.
            var ownModified: Int64
        }
        var item: Item?
        var seenLinks = Set<FileIdentity>()
        // Per level: whether something was deleted inside the open directory,
        // which makes it a candidate for removal if it ended up empty.
        var emptied: [Bool] = []

        func markEmptied(level: Int) {
            if level >= 0, level < emptied.count { emptied[level] = true }
        }

        func open(level: Int) {
            if emptied.count <= level { emptied.append(contentsOf: repeatElement(false, count: level - emptied.count + 1)) }
            emptied[level] = false
        }

        /// Size to charge for a file: zero for another name of one already counted.
        func chargeableSize(_ stat: EntryStat) -> Int64 {
            guard stat.linkCount > 1, stat.kind == .file else { return stat.allocated }
            return seenLinks.insert(FileIdentity(device: stat.device, inode: stat.inode)).inserted ? stat.allocated : 0
        }

        /// Adds everything at or below `path` to the total.
        func measureKept(_ path: String) {
            guard let keptWalker = FileTreeWalker(root: path) else { return }
            while let entry = keptWalker.next() {
                guard let stat = entry.stat else { continue }
                switch entry.visit {
                case .enterDirectory: result.total += stat.allocated
                case .file: result.total += chargeableSize(stat)
                case .leaveDirectory, .unreadableDirectory, .skipped: continue
                }
            }
        }

        let keptLevel = if case .items(let depth) = unit { max(1, depth) } else { 1 }
        // Kept entries directly inside are measured before anything else, so a
        // file they share through a hard link with the rest is not counted as
        // freeable. Deeper ones are measured as the walk reaches them.
        if keptLevel == 1 {
            for name in kept {
                measureKept(PathUtilities.join(root, name))
            }
        }

        while let entry = walker.next() {
            let level = entry.level
            if level == keptLevel, !kept.isEmpty, kept.contains(entry.name) {
                // Never judged or removed.
                if keptLevel > 1 { measureKept(entry.path) }
                if case .enterDirectory = entry.visit { walker.skipContents(of: entry) }
                continue
            }
            switch entry.visit {
            case .enterDirectory:
                guard let stat = entry.stat else { continue }
                if item != nil {
                    item?.size += stat.allocated
                } else if level > 0, case .items(let depth) = unit, level == depth {
                    item = Item(level: level, path: entry.path, size: stat.allocated, newestUse: .min, ownModified: stat.modified)
                } else {
                    result.total += stat.allocated
                    open(level: level)
                }

            case .leaveDirectory, .unreadableDirectory:
                if let current = item {
                    guard current.level == level else { continue }
                    item = nil
                    result.total += current.size
                    let lastUse = current.newestUse == .min ? current.ownModified : current.newestUse
                    guard lastUse < cutoff else { continue }
                    result.unused += current.size
                    guard delete else { continue }
                    if let failure = FileRemover.remove(current.path) {
                        result.failures.append(failure)
                    } else {
                        result.removed += current.size
                    }
                } else if delete, level > 0, level < emptied.count, emptied[level] {
                    // Tidy up folders this sweep emptied; rmdir refuses the rest.
                    if rmdir(entry.path) == 0 { markEmptied(level: level - 1) }
                }

            case .file:
                guard let stat = entry.stat else { continue }
                let size = chargeableSize(stat)
                if var current = item {
                    current.size += size
                    current.newestUse = max(current.newestUse, stat.lastUsed)
                    item = current
                    continue
                }
                result.total += size
                guard level > 0, stat.lastUsed < cutoff else { continue }
                result.unused += size
                guard delete else { continue }
                if unlink(entry.path) == 0 {
                    result.removed += size
                    markEmptied(level: level - 1)
                } else {
                    result.failures.append("\(entry.path): \(String(cString: strerror(errno)))")
                }

            case .skipped:
                continue
            }
        }
        return result
    }
}
