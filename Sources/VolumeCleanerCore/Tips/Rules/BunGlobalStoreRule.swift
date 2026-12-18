/// Bun projects that each hold a full `node_modules`, where Bun's global store
/// would keep one copy of each package and link it into every project.
public struct BunGlobalStoreRule: TipRule {
    public static let minimumProjects = 3
    public static let minimumTotalSize: Int64 = 500_000_000
    /// A `node_modules` already made of links to the store is a few megabytes;
    /// smaller ones are not counted.
    public static let minimumFolderSize: Int64 = 20_000_000

    public let id = "bun-global-store"
    public let kind = TipKind.setting

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        let evidence = input.rebuildableEvidence(named: ["node_modules"], ecosystem: .node, minimumSize: Self.minimumFolderSize) {
            $0.managers.contains(.bun)
        }
        let total = evidence.totalSize
        guard evidence.count >= Self.minimumProjects, total >= Self.minimumTotalSize else { return nil }

        let environment = input.environment
        if environment.environmentFlag("BUN_INSTALL_GLOBAL_STORE") { return nil }
        let file = Self.globalConfigFile(environment)
        let settings = environment.contents(ofFile: file).map(TOMLSettings.init)
        if settings?.bool("globalStore", in: "install") == true { return nil }

        var caveats = [
            localized("""
                The store is used only with the isolated linker, which the snippet also sets. A project's own \
                bunfig.toml overrides these keys.
                """),
            localized("""
                A project picks the setting up the next time you run `bun install` in it; switching it to the \
                isolated linker reinstalls its node_modules from scratch.
                """),
            localized("""
                Patched and trusted packages, their dependencies, and `workspace:`, `file:` and `link:` dependencies \
                stay inside each project.
                """),
            localized("""
                Code that imports a package it never declared can stop resolving: declare it, or set \
                `globalStore = false`.
                """),
            localized("""
                `bun pm cache rm` deletes the shared store, and every project using it stops working until you run \
                `bun install` in it again.
                """),
        ]
        if settings?.hasTable("install") == true {
            caveats.insert(localized("Your \(file) already has an `[install]` section: add the two keys to it."), at: 0)
        }

        return Tip(
            id: id, kind: kind, ecosystem: .node,
            title: localized("Share one package store between Bun projects"),
            detail: localized("""
                \(evidence.count) Bun projects each keep their own copy of their packages in node_modules. \
                With the global store, Bun keeps one copy of each package in its cache and fills node_modules \
                with links to it.
                """),
            involvedSize: total, evidence: evidence,
            snippet: .config(file: file, text: "[install]\nlinker = \"isolated\"\nglobalStore = true"),
            caveats: caveats,
            learnMore: "https://bun.com/docs/pm/global-store"
        )
    }

    /// Bun reads `$XDG_CONFIG_HOME/.bunfig.toml` instead of the one in the
    /// home folder when that variable is an absolute path.
    static func globalConfigFile(_ environment: TipEnvironment) -> String {
        if let xdg = environment.environmentValue("XDG_CONFIG_HOME"), xdg.hasPrefix("/") {
            return PathUtilities.join(xdg, ".bunfig.toml")
        }
        return "~/.bunfig.toml"
    }
}
