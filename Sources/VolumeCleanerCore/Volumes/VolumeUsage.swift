/// What fills a volume: the known cleanup locations by category, everything
/// else, and free space.
public struct VolumeUsage: Sendable, Equatable {
    public enum Kind: Sendable, Hashable {
        case category(CleanupCategory)
        /// Used space outside the known locations.
        case other
        case free
    }

    public struct Segment: Sendable, Equatable, Identifiable {
        public let kind: Kind
        public let bytes: Int64

        public var id: Kind { kind }
    }

    /// Categories with something in them, biggest first, then other and free.
    public let segments: [Segment]

    /// `sizes` are the measured locations of each category by absolute path.
    /// Those on another of the `mounted` volumes are left out.
    public init(of volume: Volume, mounted: [Volume], sizes: [CleanupCategory: [String: Int64]]) {
        // In the categories' own order first, so equal sizes never swap places.
        let categories = CleanupCategory.allCases
            .map { category in
                let bytes = sizes[category, default: [:]].reduce(Int64(0)) { sum, location in
                    Self.volume(holding: location.key, among: mounted)?.id == volume.id ? sum + location.value : sum
                }
                return Segment(kind: .category(category), bytes: bytes)
            }
            .filter { $0.bytes > 0 }
            .sorted { $0.bytes > $1.bytes }
        // Files that share blocks (APFS clones) are measured once each, so the
        // categories can add up to more than the volume says is used.
        let other = max(0, volume.usedCapacity - categories.reduce(0) { $0 + $1.bytes })
        segments = categories + [
            Segment(kind: .other, bytes: other),
            Segment(kind: .free, bytes: volume.availableCapacity),
        ]
    }

    /// The part of the bar `segment` takes. Relative to the segments rather
    /// than the capacity, so they always fill the bar exactly.
    public func share(of segment: Segment) -> Double {
        let total = segments.reduce(0) { $0 + $1.bytes }
        return total > 0 ? Double(segment.bytes) / Double(total) : 0
    }

    /// The volume with the deepest mount point above `path`.
    private static func volume(holding path: String, among volumes: [Volume]) -> Volume? {
        volumes
            .filter { path == $0.path || path.hasPrefix($0.path.hasSuffix("/") ? $0.path : $0.path + "/") }
            .max { $0.path.count < $1.path.count }
    }
}
