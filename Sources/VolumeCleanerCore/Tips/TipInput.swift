/// A finished scan and its surroundings, as tip rules see them.
public struct TipInput: Sendable {
    public let root: FileNode
    /// Where `root` is on disk.
    public let rootPath: String
    public let projects: ProjectIndex
    /// The projects of `projects` the user works on, biggest rebuildable size
    /// first: without the ones applications keep for themselves in
    /// `~/Library` or in hidden folders (editor extensions, bundled tools).
    /// Rules look at these.
    public let userProjects: [DetectedProject]
    public let environment: TipEnvironment

    public init(root: FileNode, rootPath: String, projects: ProjectIndex, environment: TipEnvironment) {
        self.root = root
        self.rootPath = rootPath
        self.projects = projects
        self.environment = environment
        userProjects = UserProjects.select(from: projects, rootPath: rootPath, home: environment.home)
    }

    /// Builds the project index from the tree.
    public init(root: FileNode, rootPath: String, environment: TipEnvironment = TipEnvironment()) {
        self.init(
            root: root, rootPath: rootPath, projects: ProjectIndex(root: root, rootPath: rootPath),
            environment: environment
        )
    }

    /// The node at an absolute path (or one starting with `~`), or `nil` when
    /// the scan did not reach it: outside the scan root, missing, or inside a
    /// folder too small to have been listed.
    public func node(at path: String) -> FileNode? {
        guard let components = components(of: environment.expand(path)) else { return nil }
        return root.descendant(at: components)
    }

    /// Rebuildable folders of `ecosystem` called one of `names`, at least
    /// `minimumSize` big, in the projects that pass `include`; biggest first.
    func rebuildableEvidence(
        named names: Set<String>, ecosystem: Ecosystem, minimumSize: Int64 = 0,
        in include: (DetectedProject) -> Bool
    ) -> [TipEvidence] {
        userProjects
            .filter(include)
            .flatMap { $0.rebuildable }
            .filter { names.contains($0.name) && $0.ecosystem == ecosystem && $0.size >= minimumSize }
            .map { TipEvidence(path: $0.path, size: $0.size) }
            .biggestFirst()
    }

    /// Path components of `path` below the scan root, or `nil` when it is not
    /// inside it.
    private func components(of path: String) -> [String]? {
        let base = rootPath.hasSuffix("/") ? String(rootPath.dropLast()) : rootPath
        if path == base || path == rootPath { return [] }
        guard path.hasPrefix(base + "/") else { return nil }
        return path.dropFirst(base.count + 1).split(separator: "/").map(String.init)
    }
}
