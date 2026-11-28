/// Something for the user to copy. Tips never run or write anything themselves.
public enum TipSnippet: Sendable, Equatable {
    /// A command to run in a terminal.
    case command(String)
    /// Lines to add to a configuration file. `file` is shown as is and may
    /// start with `~`.
    case config(file: String, text: String)

    /// The text to copy.
    public var text: String {
        switch self {
        case .command(let command): command
        case .config(_, let text): text
        }
    }
}
