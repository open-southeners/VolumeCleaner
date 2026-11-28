import Foundation

/// Live counters of a running scan. The scanner writes to it from many threads;
/// a UI reads `snapshot` whenever it wants to redraw.
public final class ScanProgress: Sendable {
    public struct Snapshot: Sendable, Equatable {
        public var entries = 0
        public var bytes: Int64 = 0
        public var currentPath = ""
        /// When the scan last reported anything. A long silence usually means
        /// the system is holding a folder back, e.g. behind a permission prompt.
        public var lastActivity = Date.now
    }

    private let state = Locked(Snapshot())

    public init() {}

    public var snapshot: Snapshot {
        state.withLock { $0 }
    }

    func add(entries: Int, bytes: Int64, path: String?) {
        state.withLock {
            $0.entries += entries
            $0.bytes += bytes
            if let path { $0.currentPath = path }
            $0.lastActivity = .now
        }
    }
}
