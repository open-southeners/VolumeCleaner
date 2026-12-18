import Foundation
import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct TipRuleTests {
    private typealias T = TipTree

    // MARK: - Bun

    @Test func bunFiresWithEnoughProjects() throws {
        let input = T.input([T.projects(3, .bun, folder: "node_modules", megabytes: 200)])
        let tip = try #require(BunGlobalStoreRule().tip(for: input))
        #expect(tip.id == "bun-global-store")
        #expect(tip.kind == .setting)
        #expect(tip.ecosystem == .node)
        #expect(tip.evidence.map(\.path) == ["p2", "p1", "p0"].map { "\(T.home)/Projects/\($0)/node_modules" })
        #expect(tip.evidence.map(\.size) == [202, 201, 200].map { $0 * T.megabyte })
        #expect(tip.involvedSize == 603 * T.megabyte)
        #expect(tip.snippet == .config(file: "~/.bunfig.toml", text: "[install]\nlinker = \"isolated\"\nglobalStore = true"))
        #expect(tip.learnMore == "https://bun.com/docs/pm/global-store")
    }

    @Test func bunNeedsEnoughProjectsAndSize() {
        #expect(BunGlobalStoreRule().tip(for: T.input([T.projects(2, .bun, folder: "node_modules", megabytes: 400)])) == nil)
        #expect(BunGlobalStoreRule().tip(for: T.input([T.projects(4, .bun, folder: "node_modules", megabytes: 100)])) == nil)
        // Linked node_modules of projects already on the store are not counted.
        let linked = T.folder("Projects", [
            T.project("a", .bun, folder: "node_modules", megabytes: 300),
            T.project("b", .bun, folder: "node_modules", megabytes: 300),
            T.project("c", .bun, folder: "node_modules", megabytes: 5),
        ])
        #expect(BunGlobalStoreRule().tip(for: T.input([linked])) == nil)
        // npm projects are not Bun projects.
        #expect(BunGlobalStoreRule().tip(for: T.input([T.projects(5, .npm, folder: "node_modules", megabytes: 400)])) == nil)
    }

    @Test(arguments: [
        "[install]\nglobalStore = true\n",
        "[install]\nlinker = \"isolated\"\nglobalStore = \"true\" # shared\n",
        "install.globalStore = true\n",
    ])
    func bunSkipsWhenTheStoreIsOn(config: String) {
        let input = T.input(
            [T.projects(3, .bun, folder: "node_modules", megabytes: 200)],
            config: FakeConfig(files: ["\(T.home)/.bunfig.toml": config])
        )
        #expect(BunGlobalStoreRule().tip(for: input) == nil)
    }

    @Test func bunStillFiresWhenTheStoreIsOffOrElsewhere() throws {
        let projects = [T.projects(3, .bun, folder: "node_modules", megabytes: 200)]
        let off = FakeConfig(files: ["\(T.home)/.bunfig.toml": "[install]\nglobalStore = false\n"])
        let tip = try #require(BunGlobalStoreRule().tip(for: T.input(projects, config: off)))
        #expect(tip.caveats.first?.contains("already has an `[install]` section") == true)

        let commented = FakeConfig(files: ["\(T.home)/.bunfig.toml": "[run]\n# globalStore = true\nglobalStore = true\n"])
        #expect(BunGlobalStoreRule().tip(for: T.input(projects, config: commented)) != nil)
    }

    @Test func bunReadsXDGConfigAndEnvironment() throws {
        let projects = [T.projects(3, .bun, folder: "node_modules", megabytes: 200)]
        let xdg = FakeConfig(
            files: ["/cfg/.bunfig.toml": "[install]\nglobalStore = true\n"], environment: ["XDG_CONFIG_HOME": "/cfg"]
        )
        #expect(BunGlobalStoreRule().tip(for: T.input(projects, config: xdg)) == nil)
        // With XDG_CONFIG_HOME set, Bun ignores the file in the home folder.
        let ignored = FakeConfig(
            files: ["\(T.home)/.bunfig.toml": "[install]\nglobalStore = true\n"], environment: ["XDG_CONFIG_HOME": "/cfg"]
        )
        let tip = try #require(BunGlobalStoreRule().tip(for: T.input(projects, config: ignored)))
        #expect(tip.snippet == .config(file: "/cfg/.bunfig.toml", text: tip.snippet?.text ?? ""))

        let variable = FakeConfig(environment: ["BUN_INSTALL_GLOBAL_STORE": "1"])
        #expect(BunGlobalStoreRule().tip(for: T.input(projects, config: variable)) == nil)
        let zero = FakeConfig(environment: ["BUN_INSTALL_GLOBAL_STORE": "0"])
        #expect(BunGlobalStoreRule().tip(for: T.input(projects, config: zero)) != nil)
    }

    // MARK: - Cargo

    @Test func cargoFiresWithEnoughBuildOutput() throws {
        let input = T.input([T.projects(3, .cargo, folder: "target", megabytes: 700)])
        let tip = try #require(CargoSharedTargetRule().tip(for: input))
        #expect(tip.kind == .setting)
        #expect(tip.ecosystem == .rust)
        #expect(tip.involvedSize == 2_103 * T.megabyte)
        #expect(tip.evidence.first?.path == "\(T.home)/Projects/p2/target")
        #expect(tip.snippet == .config(
            file: "~/.cargo/config.toml", text: "[build]\ntarget-dir = \"\(T.home)/.cargo/target\""
        ))
    }

    @Test func cargoNeedsEnoughProjectsAndSize() {
        #expect(CargoSharedTargetRule().tip(for: T.input([T.projects(2, .cargo, folder: "target", megabytes: 2_000)])) == nil)
        #expect(CargoSharedTargetRule().tip(for: T.input([T.projects(3, .cargo, folder: "target", megabytes: 600)])) == nil)
        // Maven's target folders are not Cargo's.
        let maven = T.projects(3, .maven, folder: "target", megabytes: 1_000)
        #expect(CargoSharedTargetRule().tip(for: T.input([maven])) == nil)
    }

    @Test(arguments: [
        ["\(TipTree.home)/.cargo/config.toml": "[build]\ntarget-dir = \"/tmp/t\"\n"],
        ["\(TipTree.home)/.cargo/config": "[build]\nbuild-dir = \"/tmp/b\"\n"],
        ["\(TipTree.home)/.cargo/config.toml": "build.target-dir = \"/tmp/t\"\n"],
    ])
    func cargoSkipsWhenOutputIsAlreadyMoved(files: [String: String]) {
        let input = T.input([T.projects(3, .cargo, folder: "target", megabytes: 1_000)], config: FakeConfig(files: files))
        #expect(CargoSharedTargetRule().tip(for: input) == nil)
    }

    @Test(arguments: ["CARGO_TARGET_DIR", "CARGO_BUILD_TARGET_DIR", "CARGO_BUILD_BUILD_DIR"])
    func cargoSkipsWhenTheEnvironmentMovesOutput(variable: String) {
        let input = T.input(
            [T.projects(3, .cargo, folder: "target", megabytes: 1_000)],
            config: FakeConfig(environment: [variable: "/tmp/t"])
        )
        #expect(CargoSharedTargetRule().tip(for: input) == nil)
    }

    @Test func cargoFollowsCargoHome() throws {
        let projects = [T.projects(3, .cargo, folder: "target", megabytes: 1_000)]
        let moved = FakeConfig(
            files: ["/opt/cargo/config.toml": "[build]\ntarget-dir = \"/tmp/t\"\n"], environment: ["CARGO_HOME": "/opt/cargo"]
        )
        #expect(CargoSharedTargetRule().tip(for: T.input(projects, config: moved)) == nil)
        let unrelated = FakeConfig(
            files: ["/opt/cargo/config.toml": "[net]\nretry = 3\n"], environment: ["CARGO_HOME": "/opt/cargo"]
        )
        let tip = try #require(CargoSharedTargetRule().tip(for: T.input(projects, config: unrelated)))
        #expect(tip.snippet == .config(file: "/opt/cargo/config.toml", text: "[build]\ntarget-dir = \"/opt/cargo/target\""))
    }

    // MARK: - npm

    @Test func npmFiresForManyLargeProjects() throws {
        let tip = try #require(NpmSharedStoreRule().tip(for: T.input([T.projects(5, .npm, folder: "node_modules", megabytes: 400)])))
        #expect(tip.kind == .alternative)
        #expect(tip.evidence.count == 5)
        #expect(tip.involvedSize == 2_010 * T.megabyte)
        #expect(tip.snippet == nil)
    }

    @Test func npmNeedsEnoughProjectsAndSize() {
        #expect(NpmSharedStoreRule().tip(for: T.input([T.projects(4, .npm, folder: "node_modules", megabytes: 900)])) == nil)
        #expect(NpmSharedStoreRule().tip(for: T.input([T.projects(6, .npm, folder: "node_modules", megabytes: 300)])) == nil)
        // A project that also has another lockfile is not counted.
        let mixed = T.folder("Projects", (0..<5).map {
            T.folder("m\($0)", [T.blob("node_modules", megabytes: 600, rebuildable: .node)], managers: [.npm, .pnpm])
        })
        #expect(NpmSharedStoreRule().tip(for: T.input([mixed])) == nil)
    }

    // MARK: - Yarn

    private func yarnProject(_ name: String, cache megabytes: Int64) -> FileNode {
        T.project(name, .yarn, folder: "node_modules", megabytes: 50, extra: [
            T.folder(".yarn", [T.blob("cache", megabytes: megabytes), T.blob("releases", megabytes: 3)]),
        ])
    }

    @Test func yarnFiresForLocalCaches() throws {
        let input = T.input([T.folder("Projects", [yarnProject("a", cache: 120), yarnProject("b", cache: 200)])])
        let tip = try #require(YarnGlobalCacheRule().tip(for: input))
        #expect(tip.evidence == [
            TipEvidence(path: "\(T.home)/Projects/b/.yarn/cache", size: 200 * T.megabyte),
            TipEvidence(path: "\(T.home)/Projects/a/.yarn/cache", size: 120 * T.megabyte),
        ])
        #expect(tip.involvedSize == 320 * T.megabyte)
        #expect(tip.snippet == .config(file: ".yarnrc.yml in each project", text: "enableGlobalCache: true"))
    }

    @Test func yarnNeedsEnoughCaches() {
        #expect(YarnGlobalCacheRule().tip(for: T.input([T.folder("P", [yarnProject("a", cache: 900)])])) == nil)
        #expect(YarnGlobalCacheRule().tip(for: T.input([T.folder("P", [yarnProject("a", cache: 100), yarnProject("b", cache: 100)])])) == nil)
        // Without a .yarn/cache there is nothing to go on.
        let plain = T.projects(4, .yarn, folder: "node_modules", megabytes: 500)
        #expect(YarnGlobalCacheRule().tip(for: T.input([plain])) == nil)
    }

    @Test func yarnSkipsProjectsAlreadyOnTheGlobalCache() {
        let projects = [T.folder("P", [yarnProject("a", cache: 200), yarnProject("b", cache: 200)])]
        let config = FakeConfig(files: [
            "\(T.home)/P/a/.yarnrc.yml": "nodeLinker: node-modules\nenableGlobalCache: true # shared\n",
        ])
        #expect(YarnGlobalCacheRule().tip(for: T.input(projects, config: config)) == nil)
        let off = FakeConfig(files: [
            "\(T.home)/P/a/.yarnrc.yml": "enableGlobalCache: false\npackageExtensions:\n  enableGlobalCache: true\n",
        ])
        #expect(YarnGlobalCacheRule().tip(for: T.input(projects, config: off)) != nil)
    }

    // MARK: - Python

    @Test func pythonFiresForManyEnvironments() throws {
        let tip = try #require(PythonVenvsRule().tip(for: T.input([T.projects(5, .pip, folder: ".venv", megabytes: 200)])))
        #expect(tip.kind == .alternative)
        #expect(tip.ecosystem == .python)
        #expect(tip.evidence.count == 5)
        #expect(tip.snippet == .command("uv venv && uv pip install -r requirements.txt"))
    }

    @Test func pythonLeavesUvProjectsOut() {
        #expect(PythonVenvsRule().tip(for: T.input([T.projects(5, .uv, folder: ".venv", megabytes: 400)])) == nil)
        #expect(PythonVenvsRule().tip(for: T.input([T.projects(4, .poetry, folder: "venv", megabytes: 400)])) == nil)
        #expect(PythonVenvsRule().tip(for: T.input([T.projects(6, .pip, folder: ".venv", megabytes: 100)])) == nil)
    }

    // MARK: - Dormant projects

    private var dormantTree: FileNode {
        T.folder("Projects", [
            T.project("old-big", .npm, folder: "node_modules", megabytes: 800, sourcesModified: T.longAgo),
            T.project("old-rust", .cargo, folder: "target", megabytes: 400, sourcesModified: T.longAgo),
            T.project("old-small", .npm, folder: "node_modules", megabytes: 50, sourcesModified: T.longAgo),
            T.project("new-big", .npm, folder: "node_modules", megabytes: 3_000),
        ])
    }

    @Test func dormantProjectsAreSelectedByAgeAndSize() throws {
        let input = T.input([dormantTree])
        let selected = DormantProjects.select(
            from: input.projects, olderThan: input.environment.dormantCutoff,
            minimumSize: DormantProjectsRule.minimumProjectSize
        )
        #expect(selected.map(\.name) == ["old-big", "old-rust"])

        let tip = try #require(DormantProjectsRule().tip(for: input))
        #expect(tip.kind == .review)
        #expect(tip.ecosystem == nil)
        #expect(tip.snippet == nil)
        #expect(tip.involvedSize == 1_200 * T.megabyte)
        #expect(tip.evidence.map(\.path) == ["old-big/node_modules", "old-rust/target"].map { "\(T.home)/Projects/\($0)" })
        #expect(tip.detail.hasPrefix("2 projects have not changed in more than 180 days"))
    }

    @Test func dormantProjectsNeedEnoughSizeAndAge() {
        let small = T.folder("Projects", [
            T.project("old", .npm, folder: "node_modules", megabytes: 900, sourcesModified: T.longAgo),
        ])
        #expect(DormantProjectsRule().tip(for: T.input([small])) == nil)
        // With a longer window nothing is old enough.
        #expect(DormantProjectsRule().tip(for: T.input([dormantTree], dormantDays: 500)) == nil)
    }

    // MARK: - Xcode archives

    private func archives(_ sizes: [Int64]) -> FileNode {
        T.folder("Library", [T.folder("Developer", [T.folder("Xcode", [T.folder("Archives", [
            T.folder("2025-01-02", sizes.enumerated().map { T.blob("App \($0.offset).xcarchive", megabytes: $0.element) }),
            T.blob("2024-06-01", megabytes: 700),
        ])])])])
    }

    @Test func xcodeArchivesFireAboveTheThreshold() throws {
        let tip = try #require(XcodeArchivesRule().tip(for: T.input([archives([900, 600])])))
        let base = "\(T.home)/Library/Developer/Xcode/Archives"
        #expect(tip.kind == .review)
        #expect(tip.ecosystem == .apple)
        #expect(tip.involvedSize == 2_200 * T.megabyte)
        #expect(tip.evidence == [
            TipEvidence(path: "\(base)/2025-01-02/App 0.xcarchive", size: 900 * T.megabyte),
            TipEvidence(path: "\(base)/2024-06-01", size: 700 * T.megabyte),
            TipEvidence(path: "\(base)/2025-01-02/App 1.xcarchive", size: 600 * T.megabyte),
        ])
    }

    @Test func xcodeArchivesNeedSizeAndAScanThatContainsThem() {
        #expect(XcodeArchivesRule().tip(for: T.input([archives([500, 600])])) == nil)
        // A scan of another folder cannot judge the home folder.
        let elsewhere = T.input([T.folder("home", [T.folder("me", [archives([3_000])])])], rootPath: "/Volumes/Backup")
        #expect(XcodeArchivesRule().tip(for: elsewhere) == nil)
        // A scan of / reaches it.
        let wholeDisk = T.input([T.folder("home", [T.folder("me", [archives([3_000])])])], rootPath: "/")
        #expect(XcodeArchivesRule().tip(for: wholeDisk)?.evidence.first?.path
            == "\(T.home)/Library/Developer/Xcode/Archives/2025-01-02/App 0.xcarchive")
    }
}
