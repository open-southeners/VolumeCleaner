/// The "Project dependencies" cleanup: the folders of downloaded dependencies
/// and build output (`node_modules`, `vendor`, `target`, `Pods`, `.build`,
/// `.venv`…) in the user's projects. Unlike the catalog it is built from scan
/// results, so it only knows the projects of the locations that were scanned.
public enum ProjectDependencies {
    public static let id = "project-dependencies"
    /// Smaller folders are left out so the cleanup is not hundreds of
    /// trivial entries.
    public static let defaultMinimumFolderSize: Int64 = 10_000_000

    /// The cleanup for `projects` (typically `UserProjects.select`), or `nil`
    /// when no folder qualifies. Asks git, so it can take a moment.
    public static func target(
        for projects: [DetectedProject], context: CleanupContext,
        minimumFolderSize: Int64 = defaultMinimumFolderSize
    ) async -> CleanupTarget? {
        target(for: await candidates(for: projects, context: context, minimumFolderSize: minimumFolderSize), context: context)
    }

    /// The projects with folders that qualify, biggest first. A folder
    /// qualifies when it is at least `minimumFolderSize`, is still there as a
    /// rebuildable folder, and git does not track anything inside it. Without
    /// git, `vendor`, `Pods` and `build` folders are left out, since projects
    /// often commit those. Projects listed twice (overlapping scans) count once.
    public static func candidates(
        for projects: [DetectedProject], context: CleanupContext,
        minimumFolderSize: Int64 = defaultMinimumFolderSize
    ) async -> [ProjectCleanupCandidate] {
        var seen = Set<String>()
        let unique = projects.filter { seen.insert($0.path).inserted }
        let sizable = unique.map { project in
            (project, project.rebuildable.filter {
                $0.size >= minimumFolderSize && FileRemover.rebuildableProblem($0.path, home: context.home) == nil
            })
        }
        let excluded = await GitTracking.excluded(sizable.flatMap { $0.1.map(\.path) }, context: context)
        return sizable
            .compactMap { project, folders in
                let kept = folders.filter { !excluded.contains($0.path) }
                return kept.isEmpty ? nil : ProjectCleanupCandidate(project: project, folders: kept)
            }
            .sorted { $0.size != $1.size ? $0.size > $1.size : $0.project.path < $1.project.path }
    }

    /// The cleanup for candidates already worked out, e.g. again after the
    /// unused limit changed; `nil` when there are none. Full empties every
    /// candidate's folders; conservative only those of projects whose own
    /// files have not changed for `context.unusedDays`.
    public static func target(for candidates: [ProjectCleanupCandidate], context: CleanupContext) -> CleanupTarget? {
        guard !candidates.isEmpty else { return nil }
        let all = candidates.flatMap(\.folders).map(\.path)
        let dormant = candidates.filter { $0.isDormant(in: context) }
        let dormantPaths = dormant.flatMap(\.folders).map(\.path)
        let days = context.unusedDays

        // One project has a sentence of its own: with two numbers in it, the
        // sentence can't vary by the project count alone.
        let conservativeEffect = if dormant.isEmpty {
            localized("No project has gone \(days) days without changes, so nothing would be removed.")
        } else if dormant.count == 1 {
            localized("""
                Empties the dependency and build folders of one project whose files have not changed in the last \
                \(days) days. Its package manager and build tools recreate them on the next install or build.
                """)
        } else {
            localized("""
                Empties the dependency and build folders of \(dormant.count) projects whose files have not changed \
                in the last \(days) days. Their package managers and build tools recreate them on the next install \
                or build.
                """)
        }
        return CleanupTarget(
            id: id, name: localized("Project dependencies"), category: .projects,
            summary: localized("""
                Dependency and build folders of your projects, such as node_modules, vendor or target. The \
                project's package manager or build tool recreates them on the next install or build. Folders git \
                tracks are left alone.
                """),
            paths: all,
            full: CleanupPlan(
                all.map { .files(.removeRebuildable($0)) },
                effect: localized("""
                    Empties the dependency and build folders of all \(candidates.count) projects, including the \
                    ones you are working on. Their package managers and build tools recreate them on the next \
                    install or build.
                    """)
            ),
            conservative: CleanupPlan(
                dormantPaths.map { .files(.removeRebuildable($0)) },
                effect: conservativeEffect,
                // With no step there is nothing to measure, but it is known to be nothing.
                estimate: dormantPaths.isEmpty ? nothingToFree : nil
            )
        )
    }

    private static let nothingToFree: @Sendable (CleanupContext) async -> Int64? = { _ in 0 }
}
