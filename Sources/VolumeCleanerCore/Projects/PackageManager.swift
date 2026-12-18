/// A tool that installs a project's dependencies, recognised by the files it
/// leaves in the project folder.
public enum PackageManager: String, Sendable, CaseIterable, Codable {
    case npm, yarn, pnpm, bun
    case composer
    case cargo
    case goModules
    case cocoapods, swiftPM
    case uv, poetry, pip
    case gradle, maven

    public var name: String {
        switch self {
        case .npm: "npm"
        case .yarn: "Yarn"
        case .pnpm: "pnpm"
        case .bun: "Bun"
        case .composer: "Composer"
        case .cargo: "Cargo"
        case .goModules: localized("Go modules")
        case .cocoapods: "CocoaPods"
        case .swiftPM: "Swift Package Manager"
        case .uv: "uv"
        case .poetry: "Poetry"
        case .pip: "pip"
        case .gradle: "Gradle"
        case .maven: "Maven"
        }
    }

    public var ecosystem: Ecosystem {
        switch self {
        case .npm, .yarn, .pnpm, .bun: .node
        case .composer: .php
        case .cargo: .rust
        case .goModules: .go
        case .cocoapods, .swiftPM: .apple
        case .uv, .poetry, .pip: .python
        case .gradle, .maven: .jvm
        }
    }

    /// Position in `PackageManagerSet`; stable as long as cases are only appended.
    var bit: UInt16 {
        switch self {
        case .npm: 1 << 0
        case .yarn: 1 << 1
        case .pnpm: 1 << 2
        case .bun: 1 << 3
        case .composer: 1 << 4
        case .cargo: 1 << 5
        case .goModules: 1 << 6
        case .cocoapods: 1 << 7
        case .swiftPM: 1 << 8
        case .uv: 1 << 9
        case .poetry: 1 << 10
        case .pip: 1 << 11
        case .gradle: 1 << 12
        case .maven: 1 << 13
        }
    }
}
