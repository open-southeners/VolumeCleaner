import Foundation
import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct UnusedSweepTests {
    @Test func judgesFilesOneByOne() throws {
        let fixture = try Fixture()
        try fixture.file("cache/old.zip", bytes: 100 * 1024)
        try fixture.file("cache/deep/older.zip", bytes: 50 * 1024)
        try fixture.file("cache/fresh.zip", bytes: 30 * 1024, usedRecently: true)
        let cutoff = fixture.laterContext().unusedCutoff

        let measured = DiskUsage.sweep(fixture.path("cache"), unit: .files, unusedBefore: cutoff, delete: false)
        #expect(measured.unused >= 150 * 1024)
        #expect(measured.unused < measured.total)
        #expect(measured.removed == 0)
        #expect(fixture.exists("cache/old.zip"))

        let swept = DiskUsage.sweep(fixture.path("cache"), unit: .files, unusedBefore: cutoff, delete: true)
        #expect(swept.removed == measured.unused)
        #expect(swept.failures.isEmpty)
        #expect(!fixture.exists("cache/old.zip"))
        // The folder the sweep emptied goes too; the location itself stays.
        #expect(!fixture.exists("cache/deep"))
        #expect(fixture.exists("cache/fresh.zip"))
        #expect(fixture.exists("cache"))
    }

    @Test func keepsOrRemovesWholeItems() throws {
        let fixture = try Fixture()
        // One recently used file keeps its whole project folder.
        try fixture.file("derived/ProjectA/Build/a.o", bytes: 80 * 1024)
        try fixture.file("derived/ProjectA/Index/b.idx", bytes: 20 * 1024, usedRecently: true)
        try fixture.file("derived/ProjectB/Build/c.o", bytes: 60 * 1024)
        try fixture.file("derived/loose.log", bytes: 10 * 1024)
        let cutoff = fixture.laterContext().unusedCutoff

        let measured = DiskUsage.sweep(fixture.path("derived"), unit: .items(depth: 1), unusedBefore: cutoff, delete: false)
        #expect(measured.unused >= 70 * 1024)
        #expect(measured.unused < 100 * 1024)

        let swept = DiskUsage.sweep(fixture.path("derived"), unit: .items(depth: 1), unusedBefore: cutoff, delete: true)
        #expect(swept.removed == measured.unused)
        #expect(fixture.exists("derived/ProjectA/Build/a.o"))
        #expect(!fixture.exists("derived/ProjectB"))
        #expect(!fixture.exists("derived/loose.log"))
    }

    @Test func aMissingLocationIsEmpty() {
        #expect(DiskUsage.size(of: "/nope/\(UUID().uuidString)") == 0)
    }
}

@Suite(.englishText) struct FileRemoverTests {
    @Test(arguments: ["/", "/Users", "/Users/someone", "/Users/someone/Library", "/Users/someone/Documents",
                      "/Users/someone/Library/Caches", "/Users/someone/Library/Caches/", "/tmp", "relative/path"])
    func refusesProtectedLocations(path: String) {
        #expect(throws: DeletionError.self) {
            try FileRemover.validate(path, home: "/Users/someone")
        }
    }

    @Test(arguments: ["/Users/someone/.npm/_cacache", "/Users/someone/Library/Caches/Homebrew", "/Users/someone/.Trash"])
    func allowsCacheLocations(path: String) throws {
        try FileRemover.validate(path, home: "/Users/someone")
    }

    @Test func removesReadOnlyTrees() throws {
        let fixture = try Fixture()
        try fixture.file("mod/pkg/file.go")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: fixture.path("mod/pkg"))

        #expect(FileRemover.remove(fixture.path("mod")) == nil)
        #expect(!fixture.exists("mod"))
    }
}

@Suite(.englishText) struct CleanupEngineTests {
    private func cacheTarget(command: ToolCommand? = nil) -> CleanupTarget {
        CleanupTarget(
            id: "demo", name: "Demo", category: .packageManagers, summary: "", tool: command?.tool,
            paths: ["~/.demo/cache"],
            full: CleanupPlan(
                [command.map { .run($0, otherwise: [.removeContents("~/.demo/cache")]) } ?? .files(.removeContents("~/.demo/cache"))],
                effect: ""
            ),
            conservative: CleanupPlan([.files(.removeUnused("~/.demo/cache", .files))], effect: "")
        )
    }

    private func populate(_ fixture: Fixture) throws {
        try fixture.file(".demo/cache/old.tgz", bytes: 200 * 1024)
        try fixture.file(".demo/cache/fresh.tgz", bytes: 100 * 1024, usedRecently: true)
    }

    @Test func reportsBothEstimates() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let status = await CleanupEngine(context: fixture.laterContext()).status(of: cacheTarget())

        #expect(status.isPresent)
        let full = try #require(status.full.bytes)
        let conservative = try #require(status.conservative.bytes)
        #expect(full >= 300 * 1024)
        #expect(full <= status.totalSize)
        #expect(conservative >= 200 * 1024)
        #expect(conservative < full)
    }

    @Test func conservativeCleanKeepsWhatIsInUseAndEstimatesDropToZero() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let engine = CleanupEngine(context: fixture.laterContext())
        let expected = try #require(await engine.status(of: cacheTarget()).conservative.bytes)

        let report = await engine.clean(cacheTarget(), mode: .conservative)

        #expect(report.succeeded)
        #expect(report.freedBytes == expected)
        #expect(!fixture.exists(".demo/cache/old.tgz"))
        #expect(fixture.exists(".demo/cache/fresh.tgz"))
        #expect(await engine.status(of: cacheTarget()).conservative == .bytes(0))
    }

    @Test func fullCleanEmptiesTheLocationButKeepsIt() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let engine = CleanupEngine(context: fixture.laterContext())

        let report = await engine.clean(cacheTarget(), mode: .full)

        #expect(report.succeeded)
        #expect(report.freedBytes >= 300 * 1024)
        #expect(fixture.exists(".demo/cache"))
        #expect(await engine.status(of: cacheTarget()).full == .bytes(0))
    }

    @Test func dryRunTouchesNothing() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let report = await CleanupEngine(context: fixture.laterContext()).clean(cacheTarget(), mode: .full, dryRun: true)

        #expect(report.steps.map(\.status) == [.planned])
        #expect(fixture.exists(".demo/cache/old.tgz"))
    }

    @Test func prefersTheToolCommandWhenInstalled() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let runner = FakeRunner(installed: ["demo"])
        let target = cacheTarget(command: ToolCommand("demo", "cache", "clean"))

        let report = await CleanupEngine(context: fixture.laterContext(runner: runner)).clean(target, mode: .full)

        #expect(runner.commands == ["demo cache clean"])
        #expect(report.steps.map(\.status) == [.done])
        // The fake tool deletes nothing, proving the fallback did not also run.
        #expect(fixture.exists(".demo/cache/old.tgz"))
    }

    @Test func deletesFilesWhenTheToolIsMissingOrFails() async throws {
        let target = cacheTarget(command: ToolCommand("demo", "cache", "clean"))

        let missing = try Fixture()
        try populate(missing)
        let withoutTool = await CleanupEngine(context: missing.laterContext()).clean(target, mode: .full)
        #expect(withoutTool.succeeded)
        #expect(!missing.exists(".demo/cache/old.tgz"))

        let failing = try Fixture()
        try populate(failing)
        let runner = FakeRunner(installed: ["demo"], results: ["demo cache clean": CommandResult(exitCode: 1, standardError: "boom")])
        let afterFailure = await CleanupEngine(context: failing.laterContext(runner: runner)).clean(target, mode: .full)
        #expect(afterFailure.steps.map(\.status) == [.skipped, .done])
        #expect(!failing.exists(".demo/cache/old.tgz"))
    }

    @Test func aCommandWithoutFallbackIsSkippedOrReported() async throws {
        let fixture = try Fixture()
        let target = CleanupTarget(
            id: "tool-only", name: "Tool only", category: .containers, summary: "", tool: "engine", paths: ["~/.engine"],
            full: CleanupPlan([.run(ToolCommand("engine", "prune", "--until={unusedHours}h"))], effect: ""),
            conservative: nil
        )

        let skipped = await CleanupEngine(context: fixture.laterContext()).clean(target, mode: .full)
        #expect(skipped.steps.map(\.status) == [.skipped])

        let runner = FakeRunner(installed: ["engine"], results: ["engine prune --until=720h": CommandResult(exitCode: 2, standardError: "daemon down")])
        let engine = CleanupEngine(context: fixture.laterContext(runner: runner))
        let failed = await engine.clean(target, mode: .full)
        #expect(failed.steps.map(\.status) == [.failed])
        #expect(failed.steps.first?.detail == "daemon down")
        #expect(!failed.succeeded)

        let status = await engine.status(of: target)
        #expect(status.full == .unknown)
        #expect(status.conservative == .unavailable)
        #expect(!status.isPresent)
    }

    @Test func refusesACatalogEntryThatPointsAtAProtectedFolder() async throws {
        let fixture = try Fixture()
        try fixture.file("Documents/thesis.txt")
        let target = CleanupTarget(
            id: "bad", name: "Bad", category: .system, summary: "", paths: ["~/Documents"],
            full: CleanupPlan([.files(.removeContents("~/Documents"))], effect: ""), conservative: nil
        )

        let report = await CleanupEngine(context: fixture.laterContext()).clean(target, mode: .full)

        #expect(report.steps.map(\.status) == [.failed])
        #expect(fixture.exists("Documents/thesis.txt"))
    }
}

@Suite(.englishText) struct CatalogTests {
    /// MCP browser profiles hold sign-ins and break when half deleted.
    @Test func unusedMCPBrowserProfilesGoWholeAndUsedOnesStayWhole() async throws {
        let fixture = try Fixture()
        let profiles = "Library/Caches/ms-playwright-mcp"
        try fixture.file("\(profiles)/mcp-chrome-old/Default/Cookies")
        try fixture.file("\(profiles)/mcp-chrome-old/Default/Cache/data", bytes: 100 * 1024)
        try fixture.file("\(profiles)/mcp-chrome-new/Default/Cookies")
        try fixture.file("\(profiles)/mcp-chrome-new/Default/Cache/data", usedRecently: true)
        try fixture.file(".cache/chrome-devtools-mcp/chrome-profile/Default/Cookies")
        let target = try #require(CleanupCatalog.target(withID: "mcp-browsers"))
        let engine = CleanupEngine(context: fixture.laterContext())

        let unused = await engine.clean(target, mode: .conservative)

        #expect(unused.succeeded)
        #expect(!fixture.exists("\(profiles)/mcp-chrome-old"))
        #expect(!fixture.exists(".cache/chrome-devtools-mcp/chrome-profile"))
        #expect(fixture.exists("\(profiles)/mcp-chrome-new/Default/Cookies"))

        #expect(await engine.clean(target, mode: .full).succeeded)
        #expect(!fixture.exists("\(profiles)/mcp-chrome-new"))
    }

    /// History, cookies and passwords live outside the caches.
    @Test func webBrowserEntriesOnlyCoverCacheFolders() {
        let browsers = CleanupCatalog.all.filter { $0.category == .webBrowsers }
        #expect(!browsers.isEmpty)
        for path in browsers.flatMap(\.paths) {
            #expect(path.contains("/Library/Caches"), "\(path)")
        }
    }

    @Test func idsAreUniqueAndEveryPathIsUnderHome() {
        let ids = CleanupCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for target in CleanupCatalog.all {
            #expect(!target.paths.isEmpty, "\(target.id)")
            #expect(target.paths.allSatisfy { $0.hasPrefix("~/") }, "\(target.id)")
        }
    }

    @Test func nothingInTheCatalogTargetsAProtectedLocation() throws {
        let context = CleanupContext(home: "/Users/someone", runner: FakeRunner())
        for target in CleanupCatalog.all {
            for plan in [target.full, target.conservative].compactMap({ $0 }) {
                for step in plan.steps {
                    let operations: [FileOperation] = switch step {
                    case .run(_, let otherwise): otherwise
                    case .files(let operation): [operation]
                    }
                    for operation in operations {
                        try FileRemover.validate(context.expand(operation.path), home: context.home)
                        // Deletions must stay inside the locations the target declares.
                        #expect(target.paths.contains { operation.path == $0 || operation.path.hasPrefix($0 + "/") }, "\(target.id): \(operation.path)")
                    }
                }
            }
        }
    }

    @Test func readsSizesTheWayToolsPrintThem() {
        #expect(ToolEstimates.parseSize("0B", base: 1000) == 0)
        #expect(ToolEstimates.parseSize("1.5kB", base: 1000) == 1500)
        #expect(ToolEstimates.parseSize("2.5GB (40%)", base: 1000) == 2_500_000_000)
        #expect(ToolEstimates.parseSize("1.3GB", base: 1024) == Int64(1.3 * 1024 * 1024 * 1024))
        #expect(ToolEstimates.parseSize("512 MB", base: 1000) == 512_000_000)
        #expect(ToolEstimates.parseSize("lots", base: 1000) == nil)
    }

    @Test func readsDockerAndContainerReports() async {
        let docker = """
        {"Active":"2","Reclaimable":"1.5GB (60%)","Size":"2.5GB","TotalCount":"5","Type":"Images"}
        {"Active":"0","Reclaimable":"500MB","Size":"500MB","TotalCount":"3","Type":"Containers"}
        {"Active":"1","Reclaimable":"9GB","Size":"9GB","TotalCount":"1","Type":"Local Volumes"}
        {"Active":"0","Reclaimable":"250MB","Size":"250MB","TotalCount":"12","Type":"Build Cache"}
        """
        let container = #"{"containers":{"active":0,"reclaimable":1000,"sizeInBytes":1000,"total":1},"images":{"active":1,"reclaimable":500,"sizeInBytes":900,"total":2},"volumes":{"active":0,"reclaimable":7,"sizeInBytes":7,"total":1}}"#
        let runner = FakeRunner(installed: ["docker", "container"], results: [
            "docker system df --format {{json .}}": CommandResult(exitCode: 0, standardOutput: docker),
            "container system df --format json": CommandResult(exitCode: 0, standardOutput: container),
        ])
        let context = CleanupContext(home: "/Users/someone", runner: runner)

        #expect(await ToolEstimates.dockerReclaimable(context) == 2_250_000_000)
        #expect(await ToolEstimates.appleContainerReclaimable(context) == 1500)
        #expect(await ToolEstimates.dockerReclaimable(CleanupContext(home: "/Users/someone", runner: FakeRunner())) == nil)
    }
}

@Suite(.englishText) struct CommandRunnerTests {
    @Test func runsARealCommandAndCapturesBothStreams() async {
        let result = await ProcessCommandRunner().run("/bin/sh", arguments: ["-c", "echo out; echo err >&2; exit 3"], timeout: .seconds(10))
        #expect(result.exitCode == 3)
        #expect(result.combinedOutput == "out\nerr")
    }

    @Test func stopsACommandThatRunsTooLong() async {
        let result = await ProcessCommandRunner().run("/bin/sleep", arguments: ["30"], timeout: .milliseconds(300))
        #expect(result.exitCode == -1)
    }

    @Test func findsToolsOnTheSearchPath() async {
        let runner = ProcessCommandRunner()
        #expect(await runner.locate("ls") != nil)
        #expect(await runner.locate("no-such-tool-\(UUID().uuidString)") == nil)
    }
}
