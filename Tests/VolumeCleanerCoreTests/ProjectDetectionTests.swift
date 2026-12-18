import Foundation
import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct ProjectDetectionTests {
    private let everything = ScanOptions(minimumListedFileSize: 0, minimumDetailedDirectorySize: 0)

    /// The same tree scanned through the serial walk and the parallel listing.
    private func scans(_ path: String, options: ScanOptions? = nil) async throws -> [FileNode] {
        var serial = options ?? everything
        serial.parallelDepth = 0
        var parallel = options ?? everything
        parallel.parallelDepth = 8
        return [try await DiskScanner(options: serial).scan(path), try await DiskScanner(options: parallel).scan(path)]
    }

    @Test(arguments: [
        ("package-lock.json", PackageManager.npm), ("yarn.lock", .yarn), ("pnpm-lock.yaml", .pnpm),
        ("bun.lock", .bun), ("bun.lockb", .bun), ("composer.lock", .composer), ("composer.json", .composer),
        ("Cargo.toml", .cargo), ("go.mod", .goModules), ("Podfile.lock", .cocoapods), ("Podfile", .cocoapods),
        ("Package.swift", .swiftPM), ("uv.lock", .uv), ("poetry.lock", .poetry), ("requirements.txt", .pip),
        ("pyproject.toml", .pip), ("gradlew", .gradle), ("build.gradle", .gradle), ("build.gradle.kts", .gradle),
        ("settings.gradle", .gradle), ("settings.gradle.kts", .gradle), ("pom.xml", .maven),
    ])
    func eachMarkerGivesItsManager(marker: String, manager: PackageManager) async throws {
        let fixture = try Fixture()
        try fixture.file("a/b/\(marker)")
        try fixture.file("a/b/src/main.txt")
        for root in try await scans(fixture.root) {
            let project = try #require(root.descendant(at: ["a", "b"]))
            #expect(project.managers.members == [manager])
            #expect(root.child(named: "a")?.isProject == false)
            #expect(project.child(named: "src")?.isProject == false)
        }
    }

    @Test func conditionalMarkers() async throws {
        let fixture = try Fixture()
        try fixture.file("bare/package.json")
        try fixture.file("installed/package.json")
        try fixture.file("installed/node_modules/dep/index.js")
        try fixture.file("locked/package.json")
        try fixture.file("locked/yarn.lock")
        try fixture.file("locked/node_modules/dep/index.js")
        try fixture.file("uv/pyproject.toml")
        try fixture.file("uv/uv.lock")
        try fixture.file("poetry/pyproject.toml")
        try fixture.file("poetry/poetry.lock")
        // A folder named like a marker is not one.
        try fixture.directory("dir/Cargo.toml")
        for root in try await scans(fixture.root) {
            #expect(root.child(named: "bare")?.isProject == false)
            #expect(root.child(named: "installed")?.managers.members == [.npm])
            #expect(root.child(named: "locked")?.managers.members == [.yarn])
            #expect(root.child(named: "uv")?.managers.members == [.uv])
            #expect(root.child(named: "poetry")?.managers.members == [.poetry])
            #expect(root.child(named: "dir")?.isProject == false)
        }
    }

    @Test func rebuildableFoldersNeedTheirMarkerNextToThem() async throws {
        let fixture = try Fixture()
        let cases: [(project: String, marker: String?, folder: String, ecosystem: Ecosystem?)] = [
            ("node", "package-lock.json", "node_modules", .node),
            ("php", "composer.json", "vendor", .php),
            ("go", "go.mod", "vendor", nil),
            ("loose-vendor", nil, "vendor", nil),
            ("rust", "Cargo.toml", "target", .rust),
            ("loose-target", nil, "target", nil),
            ("java", "pom.xml", "target", .jvm),
            ("pods", "Podfile.lock", "Pods", .apple),
            ("swift", "Package.swift", ".build", .apple),
            ("python", "requirements.txt", ".venv", .python),
            ("python-venv", "pyproject.toml", "venv", .python),
            ("gradle", "build.gradle.kts", "build", .jvm),
            ("gradle-cache", "settings.gradle", ".gradle", .jvm),
            ("loose-build", nil, "build", nil),
            ("wrong-marker", "Cargo.toml", "node_modules", nil),
        ]
        for item in cases {
            if let marker = item.marker { try fixture.file("\(item.project)/\(marker)") }
            try fixture.file("\(item.project)/\(item.folder)/content.bin", bytes: 8 * 1024)
        }
        for root in try await scans(fixture.root) {
            for item in cases {
                let folder = try #require(root.descendant(at: [item.project, item.folder]))
                #expect(folder.rebuildable == item.ecosystem, "\(item.project)/\(item.folder)")
            }
        }
    }

    @Test func nothingIsDetectedInsideARebuildableFolder() async throws {
        let fixture = try Fixture()
        try fixture.file("app/package-lock.json")
        try fixture.file("app/node_modules/dep/package.json")
        try fixture.file("app/node_modules/dep/package-lock.json")
        try fixture.file("app/node_modules/dep/node_modules/inner/index.js")
        try fixture.file("app/node_modules/native/Cargo.toml")
        try fixture.file("app/node_modules/native/target/lib.a")
        for root in try await scans(fixture.root) {
            let modules = try #require(root.descendant(at: ["app", "node_modules"]))
            #expect(modules.rebuildable == .node)
            #expect(modules.child(named: "dep")?.isProject == false)
            #expect(modules.descendant(at: ["dep", "node_modules"])?.rebuildable == nil)
            #expect(modules.child(named: "native")?.isProject == false)
            #expect(modules.descendant(at: ["native", "target"])?.rebuildable == nil)
            #expect(ProjectIndex(root: root, rootPath: fixture.root).projects.map(\.path) == [fixture.path("app")])
        }
    }

    @Test func smallFoldersKeepTheirMarks() async throws {
        let fixture = try Fixture()
        // Big enough to be listed, unlike the small project inside it.
        try fixture.file("big/huge.bin", bytes: 2 * 1024 * 1024)
        try fixture.file("big/tool/yarn.lock")
        try fixture.file("big/tool/index.js")
        // A listed project whose rebuildable folder is under the threshold.
        try fixture.file("crate/src/data.bin", bytes: 2 * 1024 * 1024)
        try fixture.file("crate/Cargo.toml")
        try fixture.file("crate/target/debug/app")
        for root in try await scans(fixture.root, options: ScanOptions()) {
            let tool = try #require(root.descendant(at: ["big", "tool"]))
            #expect(tool.flags.contains(.detailOmitted))
            #expect(tool.managers.members == [.yarn])
            #expect(tool.sourcesModified > 0)
            let target = try #require(root.descendant(at: ["crate", "target"]))
            #expect(target.flags.contains(.detailOmitted))
            #expect(target.rebuildable == .rust)
        }
    }

    @Test func sourcesModifiedLeavesRebuildableFoldersOut() async throws {
        let fixture = try Fixture()
        try fixture.file("app/bun.lock")
        try fixture.file("app/src/index.ts")
        try fixture.file("app/node_modules/dep/index.js")
        // Reinstalled recently: the project must still look as old as its sources.
        try fixture.markUsedRecently("app/node_modules/dep/index.js")
        let newestSource = try [fixture.path("app/bun.lock"), fixture.path("app/src/index.ts")]
            .map { try #require(EntryStat.of($0)).modified }
            .max()
        for root in try await scans(fixture.root) {
            let app = try #require(root.child(named: "app"))
            #expect(app.sourcesModified == newestSource)
            #expect(app.modified > app.sourcesModified)
            #expect(app.child(named: "src")?.sourcesModified == 0)
            #expect(root.sourcesModified == 0)
        }
    }

    @Test func rescanningARebuildableFolderMarksItsRoot() async throws {
        let fixture = try Fixture()
        try fixture.file("app/package.json")
        try fixture.file("app/node_modules/dep/package.json")
        try fixture.file("app/node_modules/dep/package-lock.json")
        try fixture.file("lib/vendor/thing.php")

        for modules in try await scans(fixture.path("app/node_modules")) {
            #expect(modules.rebuildable == .node)
            #expect(modules.child(named: "dep")?.isProject == false)
        }
        // Inside one, the scan root is no project either.
        for dep in try await scans(fixture.path("app/node_modules/dep")) {
            #expect(dep.rebuildable == nil)
            #expect(!dep.isProject)
        }
        for vendor in try await scans(fixture.path("lib/vendor")) {
            #expect(vendor.rebuildable == nil)
        }
        for app in try await scans(fixture.path("app")) {
            #expect(app.managers.members == [.npm])
            #expect(app.child(named: "node_modules")?.rebuildable == .node)
        }
    }

    @Test func marksSurviveRenamingAndReplacing() async throws {
        let fixture = try Fixture()
        try fixture.file("app/pnpm-lock.yaml")
        try fixture.file("app/src/a.ts", bytes: 30 * 1024)
        try fixture.file("app/node_modules/dep/index.js", bytes: 50 * 1024)
        let root = try await DiskScanner(options: everything).scan(fixture.root)
        let app = try #require(root.child(named: "app"))

        let renamed = app.renamed("other")
        #expect(renamed.managers == app.managers)
        #expect(renamed.sourcesModified == app.sourcesModified)
        let rescanned = try await DiskScanner(options: everything).scan(fixture.path("app/node_modules"))
        #expect(rescanned.renamed("node_modules").rebuildable == .node)

        let pruned = root.replacingDescendant(at: ["app", "src"], with: nil)
        let prunedApp = try #require(pruned.child(named: "app"))
        #expect(prunedApp.managers.members == [.pnpm])
        #expect(prunedApp.sourcesModified == app.sourcesModified)
        let swapped = pruned.replacingDescendant(at: ["app", "node_modules"], with: rescanned.renamed("node_modules"))
        #expect(swapped.descendant(at: ["app", "node_modules"])?.rebuildable == .node)
        #expect(swapped.child(named: "app")?.managers.members == [.pnpm])
    }

    @Test func multiManagerProject() async throws {
        let fixture = try Fixture()
        try fixture.file("mono/bun.lock")
        try fixture.file("mono/composer.lock")
        try fixture.file("mono/Cargo.toml")
        try fixture.file("mono/node_modules/a.js", bytes: 30 * 1024)
        try fixture.file("mono/vendor/b.php", bytes: 20 * 1024)
        try fixture.file("mono/target/c.o", bytes: 40 * 1024)
        for root in try await scans(fixture.root) {
            let mono = try #require(root.child(named: "mono"))
            #expect(mono.managers.members == [.bun, .composer, .cargo])
            #expect(mono.managers.ecosystems == [.node, .php, .rust])
            let project = try #require(ProjectIndex(root: root, rootPath: fixture.root).projects.first)
            #expect(project.rebuildable.map(\.name) == ["target", "node_modules", "vendor"])
            #expect(project.rebuildable.map(\.ecosystem) == [.rust, .node, .php])
            #expect(project.ecosystems == [.node, .php, .rust])
        }
    }

    @Test func projectListSizesAndOrder() async throws {
        let fixture = try Fixture()
        try fixture.file("small/package-lock.json")
        try fixture.file("small/src/app.js", bytes: 300 * 1024)
        try fixture.file("small/node_modules/x.js", bytes: 40 * 1024)
        try fixture.file("large/Cargo.toml")
        try fixture.file("large/target/debug/app", bytes: 200 * 1024)
        try fixture.file("large/crates/inner/Cargo.toml")
        try fixture.file("large/crates/inner/target/lib.rlib", bytes: 100 * 1024)
        try fixture.file("plain/notes.txt")
        let root = try await DiskScanner(options: everything).scan(fixture.root)
        let index = ProjectIndex(root: root, rootPath: fixture.root)

        #expect(index.projects.map(\.path) == ["large", "large/crates/inner", "small"].map(fixture.path))
        let large = try #require(index.projects.first { $0.path == fixture.path("large") })
        let largeNode = try #require(root.child(named: "large"))
        let largeTarget = try #require(largeNode.child(named: "target"))
        #expect(large.size == largeNode.size)
        #expect(large.rebuildable == [RebuildableFolder(
            path: fixture.path("large/target"), name: "target", ecosystem: .rust,
            size: largeTarget.size, fileCount: 1
        )])
        #expect(large.rebuildableSize == largeTarget.size)
        #expect(large.managers == [.cargo])
        #expect(index.projects.map(\.rebuildableSize) == index.projects.map(\.rebuildableSize).sorted(by: >))

        let rust = try #require(index.rebuildableSizeByEcosystem[.rust])
        let node = try #require(index.rebuildableSizeByEcosystem[.node])
        #expect(rust == largeTarget.size + (root.descendant(at: ["large", "crates", "inner", "target"])?.size ?? 0))
        #expect(node == root.descendant(at: ["small", "node_modules"])?.size)
        #expect(index.rebuildableSizeByEcosystem.count == 2)
    }
}
