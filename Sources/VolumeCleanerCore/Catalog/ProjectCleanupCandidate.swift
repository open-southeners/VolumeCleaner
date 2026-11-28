/// A project whose dependency and build folders the "Project dependencies"
/// cleanup would empty, with the folders that qualify.
public struct ProjectCleanupCandidate: Sendable, Equatable, Identifiable {
    public let project: DetectedProject
    /// The folders that qualify, biggest first, with their sizes as scanned.
    public let folders: [RebuildableFolder]

    public var id: String { project.path }

    /// Combined scanned size of `folders`.
    public var size: Int64 {
        folders.reduce(0) { $0 + $1.size }
    }

    public init(project: DetectedProject, folders: [RebuildableFolder]) {
        self.project = project
        self.folders = folders
    }

    /// Whether the project's own files have not changed for the context's
    /// unused limit, which is what a conservative clean takes.
    public func isDormant(in context: CleanupContext) -> Bool {
        project.sourcesModified > 0 && project.sourcesModified < context.unusedCutoff
    }
}
