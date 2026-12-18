/// Yarn projects that keep their own package cache in `.yarn/cache` instead of
/// Yarn's shared one.
public struct YarnGlobalCacheRule: TipRule {
    public static let minimumProjects = 2
    public static let minimumTotalSize: Int64 = 300_000_000

    public let id = "yarn-global-cache"
    public let kind = TipKind.setting

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        let evidence = input.userProjects
            .filter { $0.managers.contains(.yarn) }
            .compactMap { project -> TipEvidence? in
                guard let cache = input.node(at: project.path)?.descendant(at: [".yarn", "cache"]),
                      cache.isDirectory, cache.size > 0,
                      !Self.usesGlobalCache(project: project.path, input.environment)
                else { return nil }
                return TipEvidence(path: PathUtilities.join(project.path, ".yarn/cache"), size: cache.size)
            }
            .biggestFirst()
        let total = evidence.totalSize
        guard evidence.count >= Self.minimumProjects, total >= Self.minimumTotalSize else { return nil }

        return Tip(
            id: id, kind: kind, ecosystem: .node,
            title: localized("Let Yarn projects share one package cache"),
            detail: localized("""
                \(evidence.count) Yarn projects keep their own package cache in .yarn/cache, which Yarn does \
                when `enableGlobalCache` is off. With it on, the default, packages are cached once in Yarn's \
                global folder for every project.
                """),
            involvedSize: total, evidence: evidence,
            snippet: .config(file: localized(".yarnrc.yml in each project"), text: "enableGlobalCache: true"),
            caveats: [
                localized("""
                    Projects that commit .yarn/cache to git on purpose (zero-installs, or an offline mirror) rely on \
                    it being there: leave those as they are.
                    """),
                localized("""
                    Run `yarn install` in the project after the change so its packages are fetched into the \
                    shared cache.
                    """),
            ],
            learnMore: "https://yarnpkg.com/configuration/yarnrc#enableGlobalCache"
        )
    }

    /// Whether the project's own `.yarnrc.yml` already turns the global cache
    /// on, which leaves `.yarn/cache` as a leftover rather than a setting.
    static func usesGlobalCache(project path: String, _ environment: TipEnvironment) -> Bool {
        guard let text = environment.contents(ofFile: PathUtilities.join(path, ".yarnrc.yml")) else { return false }
        for line in text.split(whereSeparator: \.isNewline) {
            // Top-level keys only: nested ones are indented.
            guard line.first?.isWhitespace == false, let colon = line.firstIndex(of: ":"),
                  line[..<colon].trimmingWhitespace() == "enableGlobalCache"
            else { continue }
            let value = line[line.index(after: colon)...]
            let plain = (value.firstIndex(of: "#").map { value[..<$0] } ?? value).trimmingWhitespace()
            return ["true", "\"true\"", "'true'"].contains(plain.lowercased())
        }
        return false
    }
}
