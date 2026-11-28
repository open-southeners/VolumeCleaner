import Foundation

/// The environment a cleanup runs in: whose home, what "long unused" means,
/// and how external tools are run. Tests swap these out.
public struct CleanupContext: Sendable {
    public var home: String
    /// Things untouched for this many days are fair game for a conservative clean.
    public var unusedDays: Int
    public var now: Date
    public var runner: any CommandRunning

    public init(
        home: String = NSHomeDirectory(),
        unusedDays: Int = 30,
        now: Date = .now,
        runner: any CommandRunning = ProcessCommandRunner.shared
    ) {
        self.home = home
        self.unusedDays = unusedDays
        self.now = now
        self.runner = runner
    }

    /// Unix time before which something counts as long unused.
    public var unusedCutoff: Int64 {
        Int64(now.timeIntervalSince1970) - Int64(unusedDays) * 86_400
    }

    /// Replaces a leading `~` with the home directory.
    public func expand(_ path: String) -> String {
        guard path.hasPrefix("~") else { return path }
        return home + path.dropFirst()
    }

    /// Fills the placeholders a catalog command may contain.
    func resolve(_ arguments: [String]) -> [String] {
        arguments.map { $0.replacing("{unusedHours}", with: String(unusedDays * 24)) }
    }
}
