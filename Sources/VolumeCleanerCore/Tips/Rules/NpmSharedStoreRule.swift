/// Many npm projects, each with a full copy of its packages, where pnpm or
/// Bun with its global store keep one copy on disk.
public struct NpmSharedStoreRule: TipRule {
    public static let minimumProjects = 5
    public static let minimumTotalSize: Int64 = 2_000_000_000

    public let id = "npm-shared-store"
    public let kind = TipKind.alternative

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        // Only projects npm alone installs: one that also has another lockfile
        // may already be on its way to another tool.
        let evidence = input.rebuildableEvidence(named: ["node_modules"], ecosystem: .node) {
            $0.managers.filter { $0.ecosystem == .node } == [.npm]
        }
        let total = evidence.totalSize
        guard evidence.count >= Self.minimumProjects, total >= Self.minimumTotalSize else { return nil }

        return Tip(
            id: id, kind: kind, ecosystem: .node,
            title: localized("Keep one copy of each npm package on disk"),
            detail: localized("""
                \(evidence.count) npm projects each hold a full copy of their packages in node_modules. \
                pnpm stores every package file once and hard-links or clones it into each project; Bun does \
                the same with its global store turned on.
                """),
            involvedSize: total, evidence: evidence,
            caveats: [
                localized("""
                    Switching a project to another package manager replaces its package-lock.json with that tool's \
                    lockfile, so everyone working on it and its CI have to switch too.
                    """),
                localized("""
                    Both lay out node_modules more strictly than npm: code that imports a package it never declared \
                    can stop resolving.
                    """),
            ],
            learnMore: "https://pnpm.io/motivation"
        )
    }
}
