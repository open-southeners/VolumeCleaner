/// A family of tools that share their packages and build output, used to
/// group projects, caches and rebuildable folders.
public enum Ecosystem: String, Sendable, CaseIterable, Codable {
    case node, php, rust, go, python, jvm, apple, containers

    public var name: String {
        switch self {
        case .node: "JavaScript"
        case .php: "PHP"
        case .rust: "Rust"
        case .go: "Go"
        case .python: "Python"
        case .jvm: localized("Java & Kotlin")
        case .apple: localized("Apple platforms")
        case .containers: localized("Containers")
        }
    }
}
