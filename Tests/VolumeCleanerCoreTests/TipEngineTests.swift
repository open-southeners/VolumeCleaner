import Foundation
import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct TipEngineTests {
    private typealias T = TipTree

    /// Rust build output, npm projects and dormant projects: three tips of
    /// three kinds.
    private var input: TipInput {
        T.input([
            T.projects(3, .cargo, folder: "target", megabytes: 1_000),
            T.folder("Web", (0..<5).map {
                T.project("w\($0)", .npm, folder: "node_modules", megabytes: 500, sourcesModified: T.longAgo)
            }),
        ])
    }

    @Test func tipsComeBiggestFirst() {
        let tips = TipEngine.tips(for: input)
        #expect(tips.map(\.id) == ["cargo-shared-target", "dormant-projects", "npm-shared-store"])
        #expect(tips.map(\.involvedSize) == tips.map(\.involvedSize).sorted(by: >))
        for tip in tips {
            #expect(!tip.evidence.isEmpty)
            #expect(tip.evidence.map(\.size) == tip.evidence.map(\.size).sorted(by: >))
        }
    }

    @Test func kindsFilterTips() {
        let withoutAlternatives = TipEngine.tips(for: input, kinds: [.setting, .review])
        #expect(withoutAlternatives.map(\.id) == ["cargo-shared-target", "dormant-projects"])
        #expect(TipEngine.tips(for: input, kinds: [.alternative]).map(\.id) == ["npm-shared-store"])
        #expect(TipEngine.tips(for: input, kinds: []).isEmpty)
    }

    @Test func emptyScanGivesNoTips() {
        #expect(TipEngine.tips(for: T.input([T.blob("Documents", megabytes: 90_000)])).isEmpty)
    }

    @Test func tipsWithoutEvidenceAreDropped() {
        struct Careless: TipRule {
            let id = "careless"
            let kind = TipKind.review
            func tip(for input: TipInput) -> Tip? {
                Tip(id: id, kind: kind, ecosystem: nil, title: "Nothing", detail: "Nothing.", involvedSize: 1, evidence: [])
            }
        }
        #expect(TipEngine.tips(for: input, rules: [Careless()]).isEmpty)
    }

    @Test func catalogIDsAreUniqueAndRulesAgree() {
        let ids = TipCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(TipCatalog.rule(withID: "bun-global-store") is BunGlobalStoreRule)
        for tip in TipEngine.tips(for: input) {
            let rule = TipCatalog.rule(withID: tip.id)
            #expect(rule?.kind == tip.kind)
        }
    }

    @Test func wordingFollowsTheHouseStyle() {
        let tips = TipEngine.tips(for: input)
            + [T.input([T.projects(3, .bun, folder: "node_modules", megabytes: 200)])].flatMap { TipEngine.tips(for: $0) }
        for tip in tips {
            let text = ([tip.title, tip.detail] + tip.caveats).joined(separator: " ")
            #expect(!text.contains("!"), "\(tip.id)")
            #expect(!text.lowercased().contains("you will save"), "\(tip.id)")
            #expect(tip.title.first?.isUppercase == true)
            #expect(!tip.title.hasSuffix("."))
        }
    }

    // MARK: - Input

    @Test func userProjectsLeaveApplicationDataOut() {
        let input = T.input([
            T.folder("Library", [T.folder("Application Support", [
                T.project("extension", .npm, folder: "node_modules", megabytes: 600),
            ])]),
            T.folder(".vscode", [T.project("tool", .npm, folder: "node_modules", megabytes: 600)]),
            T.project("mine", .npm, folder: "node_modules", megabytes: 10),
        ])
        #expect(input.projects.projects.count == 3)
        #expect(input.userProjects.map(\.name) == ["mine"])
    }

    @Test func scanningAHiddenFolderKeepsItsProjects() {
        let input = T.input([T.project("tool", .npm, folder: "node_modules", megabytes: 10)], rootPath: "/home/me/.config")
        #expect(input.userProjects.map(\.name) == ["tool"])
    }

    @Test func nodesAreFoundByAbsolutePath() {
        let input = T.input([T.folder("a", [T.folder("b", [T.blob("c", megabytes: 2)])])])
        #expect(input.node(at: "\(T.home)/a/b/c")?.size == 2 * T.megabyte)
        #expect(input.node(at: "~/a/b")?.name == "b")
        #expect(input.node(at: T.home) === input.root)
        #expect(input.node(at: "\(T.home)/a/missing") == nil)
        #expect(input.node(at: "/home/meadow/a") == nil)
        #expect(input.node(at: "/elsewhere") == nil)
    }

    @Test func localConfigSourceReadsSmallFiles() throws {
        let fixture = try Fixture()
        try fixture.file("small.toml", bytes: 10)
        try fixture.file("big.toml", bytes: LocalConfigSource.maximumFileSize + 1)
        try fixture.directory("folder")
        let source = LocalConfigSource()
        #expect(source.contents(ofFile: fixture.path("small.toml")) == "AAAAAAAAAA")
        #expect(source.contents(ofFile: fixture.path("big.toml")) == nil)
        #expect(source.contents(ofFile: fixture.path("folder")) == nil)
        #expect(source.contents(ofFile: fixture.path("missing")) == nil)
        #expect(source.environmentValue("PATH") != nil)
    }
}
