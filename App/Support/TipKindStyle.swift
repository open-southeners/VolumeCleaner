import VolumeCleanerCore

extension TipKind {
    /// What the kind asks of the user, for its label's help.
    var explanation: String {
        switch self {
        case .setting: String(localized: "A change to the settings of a tool you already use")
        case .alternative: String(localized: "Another tool that stores the same things more compactly")
        case .review: String(localized: "Something only you can judge")
        }
    }
}
