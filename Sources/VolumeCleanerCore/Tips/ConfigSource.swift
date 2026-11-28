/// Where tip rules read the user's settings from. Tests fake it.
public protocol ConfigSource: Sendable {
    /// Contents of a small text file, or `nil` when it is missing, unreadable
    /// or too big to be a configuration file.
    func contents(ofFile path: String) -> String?
    /// An environment variable of this process, or `nil` when it is not set.
    func environmentValue(_ name: String) -> String?
}
