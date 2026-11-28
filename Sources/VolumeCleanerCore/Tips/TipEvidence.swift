/// A file or folder found by the scan that a tip is based on.
public struct TipEvidence: Sendable, Equatable, Identifiable {
    public let path: String
    public let size: Int64

    public var id: String { path }

    public init(path: String, size: Int64) {
        self.path = path
        self.size = size
    }
}

extension [TipEvidence] {
    /// Biggest first; paths break ties so the order is stable between scans.
    func biggestFirst() -> [TipEvidence] {
        sorted { $0.size != $1.size ? $0.size > $1.size : $0.path < $1.path }
    }

    var totalSize: Int64 {
        reduce(0) { $0 + $1.size }
    }
}
