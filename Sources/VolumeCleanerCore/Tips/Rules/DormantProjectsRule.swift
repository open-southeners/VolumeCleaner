/// Projects untouched for months that still hold folders their tools can
/// recreate when work on them resumes.
public struct DormantProjectsRule: TipRule {
    /// A project's rebuildable folders must take this much to be listed.
    public static let minimumProjectSize: Int64 = 100_000_000
    public static let minimumTotalSize: Int64 = 1_000_000_000

    public let id = "dormant-projects"
    public let kind = TipKind.review

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        let projects = DormantProjects.select(
            from: input.userProjects, olderThan: input.environment.dormantCutoff, minimumSize: Self.minimumProjectSize
        )
        let evidence = projects
            .flatMap(\.rebuildable)
            .map { TipEvidence(path: $0.path, size: $0.size) }
            .biggestFirst()
        let total = evidence.totalSize
        guard total >= Self.minimumTotalSize else { return nil }

        let days = input.environment.dormantDays
        return Tip(
            id: id, kind: kind, ecosystem: nil,
            title: localized("Remove installed dependencies from projects you have not touched in a while"),
            // Two numbers in one sentence can't vary by the first alone, so one
            // project has a sentence of its own.
            detail: projects.count == 1
                ? localized("""
                    One project has not changed in more than \(days) days but still holds dependency and build \
                    folders. Its package manager and build tools recreate these folders when you install or build \
                    the project again.
                    """)
                : localized("""
                    \(projects.count) projects have not changed in more than \(days) days but still hold dependency \
                    and build folders. Their package managers and build tools recreate these folders when you install \
                    or build the project again.
                    """),
            involvedSize: total, evidence: evidence,
            caveats: [
                localized("Reinstalling downloads the packages again, and without a lockfile can pick newer versions."),
                localized("A project counts as unchanged by its own files, not by the dependency and build folders."),
            ]
        )
    }
}
