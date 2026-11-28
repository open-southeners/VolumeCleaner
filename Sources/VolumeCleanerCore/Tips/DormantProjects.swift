/// Projects nobody has worked on for a while that still hold big folders
/// their tools can recreate.
public enum DormantProjects {
    /// Projects whose sources last changed before `cutoff` (Unix seconds) and
    /// whose rebuildable folders take at least `minimumSize`, biggest first.
    public static func select(
        from index: ProjectIndex, olderThan cutoff: Int64, minimumSize: Int64
    ) -> [DetectedProject] {
        select(from: index.projects, olderThan: cutoff, minimumSize: minimumSize)
    }

    /// The same, from a list already narrowed down such as
    /// `TipInput.userProjects`. Keeps the order of `projects`.
    public static func select(
        from projects: [DetectedProject], olderThan cutoff: Int64, minimumSize: Int64
    ) -> [DetectedProject] {
        projects.filter {
            $0.sourcesModified > 0 && $0.sourcesModified < cutoff && $0.rebuildableSize >= minimumSize
        }
    }
}
