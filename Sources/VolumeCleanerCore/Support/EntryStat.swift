#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

/// The parts of `stat` the engine cares about, in a platform-neutral shape.
struct EntryStat: Sendable {
    var kind: FileNode.Kind
    /// Bytes actually allocated on disk (not the logical length).
    var allocated: Int64
    var modified: Int64
    /// Latest of access, modification and status-change time, in Unix seconds.
    var lastUsed: Int64
    var device: UInt64
    var inode: UInt64
    var linkCount: UInt64
    /// Cloud placeholder whose content is not on disk (macOS only).
    var isDataless: Bool

    init(_ st: stat) {
        switch st.st_mode & S_IFMT {
        case S_IFDIR: kind = .directory
        case S_IFREG: kind = .file
        case S_IFLNK: kind = .symlink
        default: kind = .other
        }
        allocated = Int64(st.st_blocks) * 512
        #if canImport(Darwin)
        let accessed = Int64(st.st_atimespec.tv_sec)
        let changed = Int64(st.st_ctimespec.tv_sec)
        modified = Int64(st.st_mtimespec.tv_sec)
        isDataless = st.st_flags & UInt32(SF_DATALESS) != 0
        #else
        let accessed = Int64(st.st_atim.tv_sec)
        let changed = Int64(st.st_ctim.tv_sec)
        modified = Int64(st.st_mtim.tv_sec)
        isDataless = false
        #endif
        lastUsed = max(accessed, modified, changed)
        device = UInt64(truncatingIfNeeded: st.st_dev)
        inode = UInt64(truncatingIfNeeded: st.st_ino)
        linkCount = UInt64(truncatingIfNeeded: st.st_nlink)
    }

    /// `lstat` of a path, or `nil` when it cannot be read.
    static func of(_ path: String) -> EntryStat? {
        var st = stat()
        guard lstat(path, &st) == 0 else { return nil }
        return EntryStat(st)
    }
}

/// Identity of a file on disk, used to count hard-linked files once.
struct FileIdentity: Hashable, Sendable {
    var device: UInt64
    var inode: UInt64
}

enum PathUtilities {
    static func join(_ parent: String, _ name: String) -> String {
        parent.hasSuffix("/") ? parent + name : parent + "/" + name
    }

    /// Resolves symlinks so a scan starts at the real directory.
    static func resolve(_ path: String) -> String {
        guard let resolved = realpath(path, nil) else { return path }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// Runs `body` with cloud placeholders left alone: without this, listing an
    /// iCloud folder that is not downloaded would make macOS fetch it.
    static func withoutMaterializingCloudFiles<Result>(_ body: () throws -> Result) rethrows -> Result {
        #if canImport(Darwin)
        let previous = getiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD)
        setiopolicy_np(
            IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, IOPOL_MATERIALIZE_DATALESS_FILES_OFF
        )
        defer {
            if previous >= 0 {
                setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, previous)
            }
        }
        #endif
        return try body()
    }
}
