import Foundation
@testable import VolumeCleanerCore

/// Settings and environment variables for tip rules, from dictionaries.
struct FakeConfig: ConfigSource {
    var files: [String: String] = [:]
    var environment: [String: String] = [:]

    func contents(ofFile path: String) -> String? { files[path] }

    func environmentValue(_ name: String) -> String? { environment[name] }
}

/// Builds scanned trees by hand for tip tests. The scan root is the home
/// folder unless a test says otherwise.
enum TipTree {
    static let home = "/home/me"
    static let megabyte: Int64 = 1_000_000
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let recent = Int64(now.timeIntervalSince1970) - 86_400
    static let longAgo = Int64(now.timeIntervalSince1970) - 400 * 86_400

    /// A folder whose size is the sum of its children's.
    static func folder(
        _ name: String, _ children: [FileNode] = [], managers: [PackageManager] = [],
        sourcesModified: Int64 = recent
    ) -> FileNode {
        FileNode(
            name: name, kind: .directory, size: children.reduce(0) { $0 + $1.size },
            fileCount: children.reduce(0) { $0 + $1.fileCount }, modified: recent,
            children: children.sorted { $0.size > $1.size }, managers: PackageManagerSet(managers),
            sourcesModified: managers.isEmpty ? 0 : sourcesModified
        )
    }

    /// A folder measured but not listed, of `megabytes` million bytes.
    static func blob(_ name: String, megabytes: Int64, rebuildable: Ecosystem? = nil) -> FileNode {
        FileNode(
            name: name, kind: .directory, size: megabytes * megabyte, fileCount: 1, modified: recent,
            flags: .detailOmitted, rebuildable: rebuildable
        )
    }

    /// A project folder with one rebuildable folder and a small source file.
    static func project(
        _ name: String, _ manager: PackageManager, folder: String, megabytes: Int64,
        ecosystem: Ecosystem? = nil, sourcesModified: Int64 = recent, extra: [FileNode] = []
    ) -> FileNode {
        Self.folder(
            name,
            [blob(folder, megabytes: megabytes, rebuildable: ecosystem ?? manager.ecosystem), blob("src", megabytes: 1)]
                + extra,
            managers: [manager], sourcesModified: sourcesModified
        )
    }

    static func input(
        _ children: [FileNode], rootPath: String = home, config: FakeConfig = FakeConfig(), dormantDays: Int = 180
    ) -> TipInput {
        let root = folder(rootPath, children)
        return TipInput(
            root: root, rootPath: rootPath,
            environment: TipEnvironment(home: home, now: now, dormantDays: dormantDays, config: config)
        )
    }

    static func projects(
        _ count: Int, _ manager: PackageManager, folder: String, megabytes: Int64, ecosystem: Ecosystem? = nil
    ) -> FileNode {
        TipTree.folder("Projects", (0..<count).map {
            project("p\($0)", manager, folder: folder, megabytes: megabytes + Int64($0), ecosystem: ecosystem)
        })
    }
}
