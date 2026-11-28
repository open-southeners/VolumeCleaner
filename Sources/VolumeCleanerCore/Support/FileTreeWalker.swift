#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
import CFTS
#elseif canImport(Musl)
import Musl
#endif

/// Depth-first walk of a directory tree built on `fts(3)`: the same traversal
/// `du` and `rm` use. Symlinks are never followed and the walk does not change
/// the working directory, so several walkers can run on different threads.
final class FileTreeWalker {
    enum Visit {
        /// A directory, before its contents.
        case enterDirectory
        /// A directory, after its contents.
        case leaveDirectory
        /// A directory whose contents could not be listed.
        case unreadableDirectory
        /// A file, symlink or other non-directory entry.
        case file
        /// Something that could not be examined; carries no usable data.
        case skipped
    }

    struct Entry {
        fileprivate let pointer: UnsafeMutablePointer<FTSENT>
        let visit: Visit

        /// 0 for the root of the walk, 1 for its children, and so on.
        var level: Int { Int(pointer.pointee.fts_level) }
        var pathLength: Int { Int(pointer.pointee.fts_pathlen) }
        var path: String { String(cString: pointer.pointee.fts_path) }

        var name: String {
            withUnsafePointer(to: &pointer.pointee.fts_name) {
                String(cString: UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self))
            }
        }

        var stat: EntryStat? {
            guard let statPointer = pointer.pointee.fts_statp else { return nil }
            return EntryStat(statPointer.pointee)
        }
    }

    private let stream: UnsafeMutablePointer<FTS>

    /// Returns `nil` when the root cannot be opened at all.
    init?(root: String) {
        guard let rootCopy = strdup(root) else { return nil }
        defer { free(rootCopy) }
        let arguments: [UnsafeMutablePointer<CChar>?] = [rootCopy, nil]
        guard let stream = fts_open(arguments, FTS_PHYSICAL | FTS_NOCHDIR, nil) else { return nil }
        self.stream = stream
    }

    deinit {
        fts_close(stream)
    }

    func next() -> Entry? {
        guard let pointer = fts_read(stream) else { return nil }
        let visit: Visit = switch Int32(pointer.pointee.fts_info) {
        case FTS_D: .enterDirectory
        case FTS_DP: .leaveDirectory
        case FTS_DNR: .unreadableDirectory
        case FTS_F, FTS_SL, FTS_SLNONE, FTS_DEFAULT: .file
        default: .skipped
        }
        return Entry(pointer: pointer, visit: visit)
    }

    /// Call on an `.enterDirectory` entry to leave its contents unvisited. The
    /// matching `.leaveDirectory` still arrives.
    func skipContents(of entry: Entry) {
        fts_set(stream, entry.pointer, FTS_SKIP)
    }

    /// Project markers among the entries of the directory just entered. Call
    /// right after `.enterDirectory`, at most once: fts keeps the listing it
    /// reads here and walks it next, so the directory is still read only once.
    func projectMarkersOfCurrentDirectory() -> ProjectMarkers {
        var markers: ProjectMarkers = []
        var child = fts_children(stream, 0)
        while let entry = child {
            let length = Int(entry.pointee.fts_namelen)
            let isDirectory = Int32(entry.pointee.fts_info) == FTS_D
            withUnsafePointer(to: &entry.pointee.fts_name) {
                let bytes = UnsafeBufferPointer(start: UnsafeRawPointer($0).assumingMemoryBound(to: UInt8.self), count: length)
                markers.formUnion(ProjectRules.markers(nameBytes: bytes, isDirectory: isDirectory))
            }
            child = entry.pointee.fts_link
        }
        return markers
    }
}
