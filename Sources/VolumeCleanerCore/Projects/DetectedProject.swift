/// A folder recognised as a project by its package manager files.
public struct DetectedProject: Sendable, Equatable, Identifiable {
    public let path: String
    public let managers: [PackageManager]
    public let ecosystems: [Ecosystem]
    /// Its rebuildable folders, biggest first.
    public let rebuildable: [RebuildableFolder]
    public let rebuildableSize: Int64
    /// The whole project, rebuildable folders and nested projects included.
    public let size: Int64
    /// When a file outside the rebuildable folders last changed (Unix seconds).
    public let sourcesModified: Int64

    public var id: String { path }

    public var name: String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    public init(
        path: String, managers: [PackageManager], ecosystems: [Ecosystem], rebuildable: [RebuildableFolder],
        rebuildableSize: Int64, size: Int64, sourcesModified: Int64
    ) {
        self.path = path
        self.managers = managers
        self.ecosystems = ecosystems
        self.rebuildable = rebuildable
        self.rebuildableSize = rebuildableSize
        self.size = size
        self.sourcesModified = sourcesModified
    }
}
