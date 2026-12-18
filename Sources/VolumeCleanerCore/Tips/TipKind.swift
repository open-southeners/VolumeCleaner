/// What a tip asks of the user.
public enum TipKind: String, Sendable, CaseIterable, Codable {
    /// A configuration change in a tool already in use.
    case setting
    /// Another tool that stores the same things more compactly.
    case alternative
    /// Something only the user can judge, such as projects left untouched.
    case review

    public var name: String {
        switch self {
        case .setting: localized("Setting")
        case .alternative: localized("Alternative")
        case .review: localized("Review")
        }
    }
}
