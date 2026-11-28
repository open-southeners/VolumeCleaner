/// A folder of downloaded dependencies or build output that its project's
/// tools can recreate, such as `node_modules` or `target`.
public struct RebuildableFolder: Sendable, Equatable, Identifiable {
    public let path: String
    public let name: String
    public let ecosystem: Ecosystem
    public let size: Int64
    public let fileCount: Int

    public var id: String { path }

    public init(path: String, name: String, ecosystem: Ecosystem, size: Int64, fileCount: Int) {
        self.path = path
        self.name = name
        self.ecosystem = ecosystem
        self.size = size
        self.fileCount = fileCount
    }
}
