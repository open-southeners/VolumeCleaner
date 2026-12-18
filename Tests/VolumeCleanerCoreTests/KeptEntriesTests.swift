import Foundation
import Testing
@testable import VolumeCleanerCore

/// Bun's global store: projects' node_modules link into `cache/links`, so no
/// cleanup of the cache may remove it or count it as freeable.
@Suite(.englishText) struct KeptEntriesTests {
    private let bun = CleanupCatalog.target(withID: "bun")!

    private func populate(_ fixture: Fixture) throws {
        try fixture.file(".bun/install/cache/old-pkg@1.0.0/index.js", bytes: 100 * 1024)
        try fixture.file(".bun/install/cache/fresh-pkg@2.0.0/index.js", bytes: 50 * 1024, usedRecently: true)
        // Long unused, but projects depend on it.
        try fixture.file(".bun/install/cache/links/old-pkg@1.0.0/index.js", bytes: 80 * 1024)
        // A package whose file is also linked from the store: deleting it frees nothing.
        let shared = try fixture.file(".bun/install/cache/shared@1.0.0/big.bin", bytes: 200 * 1024)
        try fixture.directory(".bun/install/cache/links/shared@1.0.0")
        try FileManager.default.linkItem(atPath: shared, toPath: fixture.path(".bun/install/cache/links/shared@1.0.0/big.bin"))
    }

    @Test func fullCleanKeepsTheStoreAndFreesWhatItEstimated() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let runner = FakeRunner(installed: ["bun"])
        let engine = CleanupEngine(context: fixture.laterContext(runner: runner))
        let status = await engine.status(of: bun)
        let estimate = try #require(status.full.bytes)
        #expect(estimate >= 150 * 1024)
        #expect(estimate < 200 * 1024)
        #expect(status.totalSize >= 430 * 1024)

        let report = await engine.clean(bun, mode: .full)

        #expect(report.succeeded)
        #expect(runner.commands.isEmpty)
        #expect(report.freedBytes == estimate)
        #expect(!fixture.exists(".bun/install/cache/old-pkg@1.0.0"))
        #expect(!fixture.exists(".bun/install/cache/shared@1.0.0"))
        #expect(fixture.exists(".bun/install/cache/links/old-pkg@1.0.0/index.js"))
        #expect(fixture.exists(".bun/install/cache/links/shared@1.0.0/big.bin"))
        #expect(await engine.status(of: bun).full == .bytes(0))
    }

    @Test func conservativeCleanKeepsTheStoreEvenWhenUnused() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let engine = CleanupEngine(context: fixture.laterContext())
        let estimate = try #require(await engine.status(of: bun).conservative.bytes)
        #expect(estimate >= 100 * 1024)
        #expect(estimate < 150 * 1024)

        let report = await engine.clean(bun, mode: .conservative)

        #expect(report.succeeded)
        #expect(report.freedBytes == estimate)
        #expect(!fixture.exists(".bun/install/cache/old-pkg@1.0.0"))
        #expect(fixture.exists(".bun/install/cache/fresh-pkg@2.0.0/index.js"))
        #expect(fixture.exists(".bun/install/cache/links/old-pkg@1.0.0/index.js"))
        #expect(fixture.exists(".bun/install/cache/links/shared@1.0.0/big.bin"))
        #expect(await engine.status(of: bun).conservative == .bytes(0))
    }

    @Test func sweepingFilesOneByOneSkipsKeptEntries() throws {
        let fixture = try Fixture()
        try fixture.file("cache/old.bin", bytes: 40 * 1024)
        try fixture.file("cache/keep/old.bin", bytes: 60 * 1024)
        try fixture.file("cache/keep.txt", bytes: 10 * 1024)
        let cutoff = fixture.laterContext().unusedCutoff

        let swept = DiskUsage.sweep(fixture.path("cache"), unit: .files, unusedBefore: cutoff, delete: true, except: ["keep", "keep.txt"])

        #expect(swept.removed >= 40 * 1024)
        #expect(swept.removed < 60 * 1024)
        #expect(swept.total >= 110 * 1024)
        #expect(!fixture.exists("cache/old.bin"))
        #expect(fixture.exists("cache/keep/old.bin"))
        #expect(fixture.exists("cache/keep.txt"))
    }

    @Test func describesWhatIsKept() async throws {
        let fixture = try Fixture()
        let engine = CleanupEngine(context: fixture.laterContext())
        #expect(engine.describe(bun.full) == ["Delete everything in ~/.bun/install/cache, except links"])
        #expect(engine.describe(try #require(bun.conservative)).allSatisfy { $0.hasSuffix(", except links") })
    }

    /// Claude Code keeps each project's memory next to its conversations.
    @Test func claudeCodeCleanupsKeepEveryProjectsMemory() async throws {
        let claude = try #require(CleanupCatalog.target(withID: "claude-code"))
        for mode in [CleanupMode.full, .conservative] {
            let fixture = try Fixture()
            try fixture.file(".claude/projects/-app/old-session.jsonl", bytes: 100 * 1024)
            try fixture.file(".claude/projects/-app/old-session/tool-results/out.txt", bytes: 50 * 1024)
            try fixture.file(".claude/projects/-app/new-session.jsonl", bytes: 20 * 1024, usedRecently: true)
            try fixture.file(".claude/projects/-app/memory/MEMORY.md", bytes: 8 * 1024)
            let engine = CleanupEngine(context: fixture.laterContext())
            let estimate = try #require(await engine.status(of: claude).estimate(for: mode).bytes)
            #expect(estimate >= 150 * 1024, "\(mode)")

            let report = await engine.clean(claude, mode: mode)

            #expect(report.succeeded, "\(mode)")
            #expect(report.freedBytes == estimate, "\(mode)")
            #expect(!fixture.exists(".claude/projects/-app/old-session.jsonl"), "\(mode)")
            #expect(!fixture.exists(".claude/projects/-app/old-session"), "\(mode)")
            #expect(fixture.exists(".claude/projects/-app/new-session.jsonl") == (mode == .conservative), "\(mode)")
            #expect(fixture.exists(".claude/projects/-app/memory/MEMORY.md"), "\(mode)")
        }
    }
}
