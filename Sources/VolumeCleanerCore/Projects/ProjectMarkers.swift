/// The project-related names seen directly inside one folder. The low bits are
/// the bits of `PackageManagerSet`, for markers that settle a manager on their
/// own; the high bits are hints that only count together with something else.
struct ProjectMarkers: OptionSet, Sendable {
    let rawValue: UInt32

    static func manager(_ manager: PackageManager) -> ProjectMarkers {
        ProjectMarkers(rawValue: UInt32(manager.bit))
    }

    static func managers(_ managers: PackageManager...) -> ProjectMarkers {
        ProjectMarkers(rawValue: UInt32(PackageManagerSet(managers).rawValue))
    }

    /// `package.json`: a project only when its `node_modules` is there too.
    static let packageJSON = ProjectMarkers(rawValue: 1 << 16)
    /// `pyproject.toml`: pip, unless a uv or Poetry lockfile says otherwise.
    static let pyproject = ProjectMarkers(rawValue: 1 << 17)
    /// A `node_modules` folder.
    static let nodeModules = ProjectMarkers(rawValue: 1 << 18)

    /// The managers these markers settle.
    var managers: PackageManagerSet {
        var managers = PackageManagerSet(rawValue: UInt16(truncatingIfNeeded: rawValue))
        if contains(.pyproject), !managers.contains(.uv), !managers.contains(.poetry) {
            managers.insert(PackageManagerSet(.pip))
        }
        if contains(.packageJSON), contains(.nodeModules), managers.isDisjoint(with: ProjectRules.nodeManagers) {
            managers.insert(PackageManagerSet(.npm))
        }
        return managers
    }
}
