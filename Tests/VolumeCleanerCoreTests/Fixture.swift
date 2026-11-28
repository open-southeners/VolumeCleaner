import Foundation
@testable import VolumeCleanerCore

/// A throwaway directory tree for a test, removed when the fixture goes away.
final class Fixture {
    let root: String

    init() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("vc-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        // Scans resolve symlinks (/var → /private/var), so compare against the real path.
        root = PathUtilities.resolve(url.path)
    }

    deinit {
        try? FileManager.default.removeItem(atPath: root)
    }

    func path(_ relative: String) -> String {
        root + "/" + relative
    }

    /// Creates a file of `bytes` bytes. Pass `usedRecently` to make it count
    /// as in use for a cleanup that runs with `laterContext`.
    @discardableResult
    func file(_ relative: String, bytes: Int = 4096, usedRecently: Bool = false) throws -> String {
        let path = path(relative)
        try FileManager.default.createDirectory(
            atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true
        )
        try Data(repeating: 0x41, count: bytes).write(to: URL(fileURLWithPath: path))
        if usedRecently { try markUsedRecently(relative) }
        return path
    }

    @discardableResult
    func directory(_ relative: String) throws -> String {
        let path = path(relative)
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        return path
    }

    /// A file's status-change time cannot be set into the past, so tests move
    /// the clock instead: cleanups run 31 days "from now" (see `laterContext`),
    /// which makes every fixture file a month old, and files marked here were
    /// used 20 days after creation, i.e. 11 days before the cleanup.
    func markUsedRecently(_ relative: String) throws {
        let seconds = Int(Date.now.timeIntervalSince1970) + 20 * 86_400
        var times = [timeval(tv_sec: seconds, tv_usec: 0), timeval(tv_sec: seconds, tv_usec: 0)]
        guard utimes(path(relative), &times) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }

    /// A cleanup context for this fixture, 31 days in the future, where
    /// "unused" means untouched for 30 days.
    func laterContext(runner: any CommandRunning = FakeRunner()) -> CleanupContext {
        CleanupContext(home: root, unusedDays: 30, now: Date.now.addingTimeInterval(31 * 86_400), runner: runner)
    }

    func exists(_ relative: String) -> Bool {
        FileManager.default.fileExists(atPath: path(relative))
    }
}

/// A command runner that records what was asked and answers from a script.
final class FakeRunner: CommandRunning {
    private let installed: Set<String>
    private let results: [String: CommandResult]
    private let log = Locked<[String]>([])

    init(installed: Set<String> = [], results: [String: CommandResult] = [:]) {
        self.installed = installed
        self.results = results
    }

    var commands: [String] { log.withLock { $0 } }

    func locate(_ tool: String) async -> String? {
        installed.contains(tool) ? "/fake/bin/\(tool)" : nil
    }

    func run(_ executable: String, arguments: [String], timeout: Duration) async -> CommandResult {
        let line = ([(executable as NSString).lastPathComponent] + arguments).joined(separator: " ")
        log.withLock { $0.append(line) }
        return results[line] ?? CommandResult(exitCode: 0)
    }
}
