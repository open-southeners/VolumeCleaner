import Foundation
import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct DiskScannerTests {
    private let everything = ScanOptions(minimumListedFileSize: 0, minimumDetailedDirectorySize: 0)

    @Test func sumsSizesAndPutsTheHeaviestFirst() async throws {
        let fixture = try Fixture()
        try fixture.file("small/a.bin", bytes: 8 * 1024)
        try fixture.file("big/b.bin", bytes: 256 * 1024)
        try fixture.file("big/nested/c.bin", bytes: 64 * 1024)
        try fixture.file("top.bin", bytes: 16 * 1024)

        let root = try await DiskScanner(options: everything).scan(fixture.root)

        #expect(root.name == fixture.root)
        #expect(root.fileCount == 4)
        #expect(root.children.map(\.name) == ["big", "top.bin", "small"])
        #expect(root.size >= Int64((8 + 256 + 64 + 16) * 1024))
        let big = try #require(root.child(named: "big"))
        #expect(big.children.map(\.name) == ["b.bin", "nested"])
    }

    @Test func matchesAnIndependentMeasurement() async throws {
        let fixture = try Fixture()
        for index in 0..<40 {
            try fixture.file("d\(index % 5)/sub\(index % 3)/f\(index).bin", bytes: 1000 * (index + 1))
        }
        // Serial and parallel paths must agree with each other and with the sweeper.
        let serial = try await DiskScanner(options: ScanOptions(parallelDepth: 0)).scan(fixture.root)
        let parallel = try await DiskScanner(options: ScanOptions(parallelDepth: 3)).scan(fixture.root)
        #expect(serial.size == parallel.size)
        #expect(serial.size == DiskUsage.size(of: fixture.root))
        #expect(serial.fileCount == 40)
        #expect(parallel.fileCount == 40)
    }

    @Test func summarisesSmallFilesInsteadOfListingThem() async throws {
        let fixture = try Fixture()
        try fixture.file("dir/large.bin", bytes: 128 * 1024)
        try fixture.file("dir/tiny1.txt", bytes: 100)
        try fixture.file("dir/tiny2.txt", bytes: 100)

        let options = ScanOptions(minimumListedFileSize: 64 * 1024, minimumDetailedDirectorySize: 0)
        let directory = try #require(try await DiskScanner(options: options).scan(fixture.root).child(named: "dir"))

        #expect(directory.children.map(\.name) == ["large.bin"])
        #expect(directory.unlistedFileCount == 2)
        #expect(directory.fileCount == 3)
        #expect(directory.unlistedFileSize > 0)
    }

    @Test func dropsTheContentsOfSmallFoldersButKeepsTheirSize() async throws {
        let fixture = try Fixture()
        try fixture.file("tiny/a.txt", bytes: 2000)
        try fixture.file("heavy/b.bin", bytes: 300 * 1024)

        let options = ScanOptions(minimumListedFileSize: 0, minimumDetailedDirectorySize: 100 * 1024)
        let root = try await DiskScanner(options: options).scan(fixture.root)
        let tiny = try #require(root.child(named: "tiny"))
        let heavy = try #require(root.child(named: "heavy"))

        #expect(tiny.flags.contains(.detailOmitted))
        #expect(tiny.children.isEmpty)
        #expect(tiny.fileCount == 1)
        #expect(tiny.size > 0)
        #expect(!heavy.flags.contains(.detailOmitted))
        #expect(heavy.children.count == 1)
    }

    @Test func countsHardLinkedFilesOnce() async throws {
        let fixture = try Fixture()
        let original = try fixture.file("a/original.bin", bytes: 200 * 1024)
        try fixture.directory("b")
        try FileManager.default.linkItem(atPath: original, toPath: fixture.path("b/link.bin"))

        let root = try await DiskScanner(options: everything).scan(fixture.root)
        let sizes = [root.child(named: "a")?.size ?? 0, root.child(named: "b")?.size ?? 0].sorted()

        #expect(root.fileCount == 2)
        #expect(sizes[1] >= 200 * 1024)
        #expect(sizes[0] < 200 * 1024)
    }

    @Test func doesNotFollowSymlinksOrEnterExcludedFolders() async throws {
        let fixture = try Fixture()
        try fixture.file("real/data.bin", bytes: 100 * 1024)
        try fixture.file("skipped/data.bin", bytes: 100 * 1024)
        try FileManager.default.createSymbolicLink(atPath: fixture.path("alias"), withDestinationPath: fixture.path("real"))

        var options = everything
        options.excludedPaths = [fixture.path("skipped")]
        let root = try await DiskScanner(options: options).scan(fixture.root)

        #expect(root.child(named: "alias")?.kind == .symlink)
        let skipped = try #require(root.child(named: "skipped"))
        #expect(skipped.flags.contains(.excluded))
        #expect(skipped.fileCount == 0)
        #expect(root.fileCount == 2)
    }

    @Test(.disabled(if: getuid() == 0, "root can read any folder, so none can be made unreadable"))
    func marksFoldersItCannotRead() async throws {
        let fixture = try Fixture()
        try fixture.file("locked/secret.bin", bytes: 50 * 1024)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: fixture.path("locked"))
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fixture.path("locked")) }

        for depth in [0, 2] {
            var options = everything
            options.parallelDepth = depth
            let root = try await DiskScanner(options: options).scan(fixture.root)
            #expect(root.child(named: "locked")?.flags.contains(.unreadable) == true)
        }
    }

    @Test func failsForAMissingPath() async {
        await #expect(throws: ScanError.self) {
            try await DiskScanner().scan("/definitely/not/here-\(UUID().uuidString)")
        }
    }

    @Test func replacingASubtreeUpdatesEveryAncestor() async throws {
        let fixture = try Fixture()
        try fixture.file("a/b/big.bin", bytes: 400 * 1024)
        try fixture.file("a/keep.bin", bytes: 100 * 1024)
        try fixture.file("z.bin", bytes: 200 * 1024)
        let root = try await DiskScanner(options: everything).scan(fixture.root)
        let removedSize = try #require(root.descendant(at: ["a", "b"])).size

        let pruned = root.replacingDescendant(at: ["a", "b"], with: nil)

        #expect(pruned.size == root.size - removedSize)
        #expect(pruned.fileCount == 2)
        #expect(pruned.descendant(at: ["a", "b"]) == nil)
        // "a" shrank below "z.bin", so the order flips.
        #expect(pruned.children.map(\.name) == ["z.bin", "a"])
        // Untouched branches are shared, not copied.
        #expect(pruned.child(named: "z.bin") === root.child(named: "z.bin"))
        #expect(root.replacingDescendant(at: ["nope"], with: nil) === root)
    }
}
