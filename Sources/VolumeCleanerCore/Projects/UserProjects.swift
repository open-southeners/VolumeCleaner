/// The projects a user works on, as opposed to the ones applications keep for
/// themselves in `~/Library` or in hidden folders (editor extensions, bundled
/// tools). Tips and the project cleanup only look at these.
public enum UserProjects {
    /// The projects of `projects` that belong to the user, in their order.
    ///
    /// - Parameters:
    ///   - rootPath: where the scan that found them started. Hidden folders
    ///     count from there, so scanning a hidden folder itself still finds
    ///     the projects inside it.
    ///   - home: the user's home folder.
    public static func select(from projects: [DetectedProject], rootPath: String, home: String) -> [DetectedProject] {
        let library = (home.hasSuffix("/") ? home : home + "/") + "Library/"
        let base = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        return projects.filter { project in
            guard !project.path.hasPrefix(library) else { return false }
            let below = project.path.hasPrefix(base) ? project.path.dropFirst(base.count) : Substring(project.path)
            return !below.split(separator: "/").contains { $0.hasPrefix(".") }
        }
    }

    /// The user's projects of a scanned tree.
    public static func select(from index: ProjectIndex, rootPath: String, home: String) -> [DetectedProject] {
        select(from: index.projects, rootPath: rootPath, home: home)
    }
}
