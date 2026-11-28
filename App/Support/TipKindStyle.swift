import VolumeCleanerCore

extension TipKind {
    /// What the kind asks of the user, for its label's help.
    var explanation: String {
        switch self {
        case .setting: "A change to the settings of a tool you already use"
        case .alternative: "Another tool that stores the same things more compactly"
        case .review: "Something only you can judge"
        }
    }
}
