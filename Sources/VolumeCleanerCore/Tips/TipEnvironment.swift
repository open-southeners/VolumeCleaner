import Foundation

/// What tip rules may know beyond the scan: whose home, what day it is, when
/// a project counts as dormant, and the user's settings. Tests swap these out.
public struct TipEnvironment: Sendable {
    public var home: String
    public var now: Date
    /// Projects whose sources have not changed for this many days are dormant.
    public var dormantDays: Int
    public var config: any ConfigSource

    public init(
        home: String = NSHomeDirectory(),
        now: Date = .now,
        dormantDays: Int = 180,
        config: any ConfigSource = LocalConfigSource()
    ) {
        self.home = home
        self.now = now
        self.dormantDays = dormantDays
        self.config = config
    }

    /// Unix time before which a project's sources count as dormant.
    public var dormantCutoff: Int64 {
        Int64(now.timeIntervalSince1970) - Int64(dormantDays) * 86_400
    }

    /// Replaces a leading `~` with the home directory.
    public func expand(_ path: String) -> String {
        guard path.hasPrefix("~") else { return path }
        return home + path.dropFirst()
    }

    public func contents(ofFile path: String) -> String? {
        config.contents(ofFile: expand(path))
    }

    /// The variable's value, or `nil` when it is unset or empty.
    public func environmentValue(_ name: String) -> String? {
        guard let value = config.environmentValue(name), !value.isEmpty else { return nil }
        return value
    }

    /// Whether a variable is set to a value tools read as "on".
    func environmentFlag(_ name: String) -> Bool {
        guard let value = environmentValue(name)?.lowercased() else { return false }
        return ["1", "true", "yes", "on"].contains(value)
    }
}
