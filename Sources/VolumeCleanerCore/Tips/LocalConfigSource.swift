import Foundation

/// Reads configuration files from disk and variables from this process's
/// environment.
public struct LocalConfigSource: ConfigSource {
    /// Files bigger than this are not configuration files.
    public static let maximumFileSize = 256 * 1024

    public init() {}

    public func contents(ofFile path: String) -> String? {
        // Symlinks are followed: dotfiles are often links into a repository.
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: Self.maximumFileSize + 1),
              data.count <= Self.maximumFileSize
        else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    public func environmentValue(_ name: String) -> String? {
        ProcessInfo.processInfo.environment[name]
    }
}
