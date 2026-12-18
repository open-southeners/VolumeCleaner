import Foundation
import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct ProjectDependenciesTests {
    private static let kilobyte = 1024
    /// Fixture folders are a few hundred kilobytes; real ones are megabytes.
    private static let minimum: Int64 = 50 * 1024

    /// A JavaScript project untouched for a month (as `laterContext` sees it)
    /// with a 200 KB `node_modules`, and a Rust project whose sources changed
    /// recently with a 300 KB `target`.
    private func populate(_ fixture: Fixture) throws {
        try fixture.file("Code/old/package.json")
        try fixture.file("Code/old/package-lock.json")
        try fixture.file("Code/old/src/index.js")
        try fixture.file("Code/old/node_modules/dep/index.js", bytes: 200 * Self.kilobyte)
        try fixture.file("Code/active/Cargo.toml")
        try fixture.file("Code/active/src/main.rs", usedRecently: true)
        try fixture.file("Code/active/target/debug/app", bytes: 300 * Self.kilobyte)
    }

    private func projects(in fixture: Fixture) async throws -> [DetectedProject] {
        let options = ScanOptions(minimumListedFileSize: 0, minimumDetailedDirectorySize: 0)
        let root = try await DiskScanner(options: options).scan(fixture.root)
        return UserProjects.select(
            from: ProjectIndex(root: root, rootPath: fixture.root), rootPath: fixture.root, home: fixture.root
        )
    }

    private func target(
        _ fixture: Fixture, runner: any CommandRunning = FakeRunner(), minimum: Int64 = minimum
    ) async throws -> CleanupTarget {
        let context = fixture.laterContext(runner: runner)
        return try #require(
            await ProjectDependencies.target(for: projects(in: fixture), context: context, minimumFolderSize: minimum)
        )
    }

    private func paths(_ plan: CleanupPlan?) -> [String] {
        (plan?.steps ?? []).compactMap { step in
            if case .files(let operation) = step { operation.path } else { nil }
        }
    }

    @Test func conservativeTakesOnlyDormantProjectsAndFullTakesAll() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let target = try await target(fixture)

        #expect(target.id == ProjectDependencies.id)
        #expect(target.category == .projects)
        #expect(paths(target.conservative) == [fixture.path("Code/old/node_modules")])
        #expect(Set(paths(target.full)) == [fixture.path("Code/old/node_modules"), fixture.path("Code/active/target")])
        #expect(Set(target.paths) == Set(paths(target.full)))
    }

    @Test func leavesSmallFoldersOut() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        try fixture.file("Code/tiny/package.json")
        try fixture.file("Code/tiny/node_modules/a.js", bytes: 8 * Self.kilobyte)

        let target = try await target(fixture)
        #expect(!target.paths.contains(fixture.path("Code/tiny/node_modules")))

        let everything = try await self.target(fixture, minimum: 0)
        #expect(everything.paths.contains(fixture.path("Code/tiny/node_modules")))

        let projects = try await projects(in: fixture)
        let none = await ProjectDependencies.target(
            for: projects, context: fixture.laterContext(), minimumFolderSize: 10_000_000
        )
        #expect(none == nil)
    }

    @Test func conservativeWithNothingDormantFreesNothing() async throws {
        let fixture = try Fixture()
        try fixture.file("active/Cargo.toml")
        try fixture.file("active/src/main.rs", usedRecently: true)
        try fixture.file("active/target/debug/app", bytes: 300 * Self.kilobyte)
        let target = try await target(fixture)

        #expect(target.conservative?.steps.isEmpty == true)
        let status = await CleanupEngine(context: fixture.laterContext()).status(of: target)
        #expect(status.conservative == .bytes(0))
        #expect((status.full.bytes ?? 0) >= 300 * 1024)
    }

    @Test func leavesFoldersGitTracksAlone() async throws {
        let fixture = try Fixture()
        for name in ["committed", "ignored", "notRepo", "broken"] {
            try fixture.file("\(name)/composer.json")
            try fixture.file("\(name)/vendor/lib/a.php", bytes: 100 * Self.kilobyte)
            try fixture.file("\(name)/package.json")
            try fixture.file("\(name)/node_modules/dep/index.js", bytes: 100 * Self.kilobyte)
            try fixture.directory("\(name)/.git")
        }
        // A project outside any repository: git is not even asked.
        try fixture.file("loose/composer.json")
        try fixture.file("loose/vendor/lib/a.php", bytes: 100 * Self.kilobyte)

        func command(_ project: String, _ folder: String) -> String {
            "git -C \(fixture.path(project)) ls-files -z -- \(folder)"
        }
        let runner = FakeRunner(installed: ["git"], results: [
            command("committed", "vendor"): CommandResult(exitCode: 0, standardOutput: "vendor/lib/a.php\0"),
            command("notRepo", "vendor"): CommandResult(exitCode: 128, standardError: "fatal: not a git repository (or any of the parent directories): .git"),
            command("notRepo", "node_modules"): CommandResult(exitCode: 128, standardError: "fatal: not a git repository (or any of the parent directories): .git"),
            command("broken", "vendor"): CommandResult(exitCode: 128, standardError: "fatal: detected dubious ownership in repository"),
            command("broken", "node_modules"): CommandResult(exitCode: 128, standardError: "fatal: detected dubious ownership in repository"),
        ])
        let target = try await target(fixture, runner: runner)

        #expect(Set(target.paths) == Set([
            "committed/node_modules", "ignored/vendor", "ignored/node_modules", "notRepo/vendor",
            "notRepo/node_modules", "broken/node_modules", "loose/vendor",
        ].map(fixture.path)))
        #expect(!runner.commands.contains { $0.contains(fixture.path("loose")) })
    }

    @Test func withoutGitLeavesCommonlyCommittedFoldersOut() async throws {
        let fixture = try Fixture()
        try fixture.file("php/composer.json")
        try fixture.file("php/vendor/lib/a.php", bytes: 100 * Self.kilobyte)
        try fixture.file("ios/Podfile")
        try fixture.file("ios/Pods/Lib/a.m", bytes: 100 * Self.kilobyte)
        try fixture.file("android/build.gradle")
        try fixture.file("android/build/out.bin", bytes: 100 * Self.kilobyte)
        try fixture.file("android/.gradle/cache.bin", bytes: 100 * Self.kilobyte)
        try fixture.file("web/package-lock.json")
        try fixture.file("web/node_modules/dep/index.js", bytes: 100 * Self.kilobyte)

        let target = try await target(fixture, runner: NoCommandRunner())

        #expect(Set(target.paths) == Set(["android/.gradle", "web/node_modules"].map(fixture.path)))
    }

    @Test func cleaningEmptiesTheFoldersAndKeepsTheProjects() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let target = try await target(fixture)
        let engine = CleanupEngine(context: fixture.laterContext())
        let estimate = try #require(await engine.status(of: target).full.bytes)

        let report = await engine.clean(target, mode: .full)

        #expect(report.succeeded)
        #expect(report.steps.allSatisfy { $0.status == .done })
        #expect(report.freedBytes >= 500 * 1024)
        #expect(report.freedBytes == estimate)
        #expect(fixture.exists("Code/old/node_modules"))
        #expect(!fixture.exists("Code/old/node_modules/dep"))
        #expect(fixture.exists("Code/old/package.json"))
        #expect(fixture.exists("Code/old/src/index.js"))
        #expect(fixture.exists("Code/active/target"))
        #expect(!fixture.exists("Code/active/target/debug"))
        #expect(fixture.exists("Code/active/src/main.rs"))
        #expect(await engine.status(of: target).full == .bytes(0))
    }

    @Test func conservativeCleanFreesWhatItEstimated() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let target = try await target(fixture)
        let engine = CleanupEngine(context: fixture.laterContext())
        let estimate = try #require(await engine.status(of: target).conservative.bytes)

        let report = await engine.clean(target, mode: .conservative)

        #expect(report.freedBytes == estimate)
        #expect(!fixture.exists("Code/old/node_modules/dep"))
        #expect(fixture.exists("Code/active/target/debug/app"))
    }

    @Test func skipsAFolderWhoseProjectFilesAreGone() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let target = try await target(fixture)
        // After the scan, the folder stops being part of a project.
        try FileManager.default.removeItem(atPath: fixture.path("Code/old/package.json"))
        try FileManager.default.removeItem(atPath: fixture.path("Code/old/package-lock.json"))
        let engine = CleanupEngine(context: fixture.laterContext())

        #expect(await engine.status(of: target).conservative == .bytes(0))
        let report = await engine.clean(target, mode: .conservative)

        #expect(report.steps.map(\.status) == [.skipped])
        #expect(report.steps.first?.detail.contains("rebuildable") == true)
        #expect(report.freedBytes == 0)
        #expect(fixture.exists("Code/old/node_modules/dep/index.js"))
    }

    @Test func skipsASymbolicLinkInPlaceOfTheFolder() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        try fixture.file("Elsewhere/precious.txt", bytes: 100 * Self.kilobyte)
        let target = try await target(fixture)
        try FileManager.default.removeItem(atPath: fixture.path("Code/old/node_modules"))
        try FileManager.default.createSymbolicLink(
            atPath: fixture.path("Code/old/node_modules"), withDestinationPath: fixture.path("Elsewhere")
        )

        let report = await CleanupEngine(context: fixture.laterContext()).clean(target, mode: .conservative)

        #expect(report.steps.map(\.status) == [.skipped])
        #expect(report.steps.first?.detail.contains("symbolic link") == true)
        #expect(fixture.exists("Elsewhere/precious.txt"))
    }

    @Test func describesEachFolder() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        let target = try await target(fixture)
        let lines = CleanupEngine(context: fixture.laterContext()).describe(try #require(target.conservative))

        #expect(lines == ["Delete the contents of \(fixture.path("Code/old/node_modules"))"])
    }

    @Test func cannotDeleteOutsideItsFoldersOrTouchAProtectedFolder() async throws {
        let fixture = try Fixture()
        try populate(fixture)
        // A project right in the home folder, and one an application keeps.
        try fixture.file("package-lock.json")
        try fixture.file("node_modules/dep/index.js", bytes: 100 * Self.kilobyte)
        try fixture.file("Library/Application Support/Tool/package-lock.json")
        try fixture.file("Library/Application Support/Tool/node_modules/dep/index.js", bytes: 100 * Self.kilobyte)
        let target = try await target(fixture)
        let context = fixture.laterContext()
        let projects = try await projects(in: fixture)

        #expect(!target.paths.contains { $0.hasPrefix(fixture.path("Library")) })
        for plan in [target.full, target.conservative].compactMap({ $0 }) {
            for step in plan.steps {
                guard case .files(let operation) = step, case .removeRebuildable(let path) = operation else {
                    Issue.record("Unexpected step \(step)")
                    continue
                }
                try FileRemover.validate(path, home: context.home)
                #expect(target.paths.contains(path))
                // Each is a rebuildable folder directly inside a user project.
                #expect(projects.contains { project in project.rebuildable.contains { $0.path == path } })
            }
        }
    }
}
