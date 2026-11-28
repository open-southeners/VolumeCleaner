import VolumeCleanerCore

/// What a scanned tree holds per ecosystem: its projects, the space each
/// ecosystem takes and where. Reads no files, but walks the whole tree, so it
/// is built off the main actor.
struct ScanAnalysis: Sendable {
    let projects: ProjectIndex
    /// Ecosystems with data, biggest first.
    let totals: [EcosystemTotal]
    /// Per ecosystem, the outermost rebuildable folders and known cache
    /// locations: what the tree shows when filtered by that ecosystem.
    let locations: [Ecosystem: [String]]

    init(root: FileNode, rootPath: String, markers: [String: CleanupTarget]) {
        projects = ProjectIndex(root: root, rootPath: rootPath)
        var sizes = projects.rebuildableSizeByEcosystem
        var locations: [Ecosystem: [String]] = [:]

        // Rebuildable folders; nothing inside one counts again.
        var names: [String] = []
        func visit(_ node: FileNode) {
            if let ecosystem = node.rebuildable {
                locations[ecosystem, default: []].append(Self.path(rootPath, names))
                return
            }
            for child in node.children where child.isDirectory {
                names.append(child.name)
                visit(child)
                names.removeLast()
            }
        }
        visit(root)

        // Known cache locations inside this root, unless already counted as
        // part of a rebuildable folder or a location of the same ecosystem.
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        for (path, target) in markers {
            guard let ecosystem = target.ecosystem, path == rootPath || path.hasPrefix(prefix) else { continue }
            let components = path.dropFirst(rootPath.count).split(separator: "/").map(String.init)
            var node = root
            var ancestor = rootPath
            var isSkipped = false
            for (index, component) in components.enumerated() {
                if node.rebuildable != nil || markers[ancestor]?.ecosystem == ecosystem {
                    isSkipped = true
                    break
                }
                guard let next = node.child(named: component) else {
                    isSkipped = true
                    break
                }
                node = next
                ancestor = Self.path(rootPath, components[...index])
            }
            guard !isSkipped, node.rebuildable == nil, node.size > 0 else { continue }
            sizes[ecosystem, default: 0] += node.size
            locations[ecosystem, default: []].append(path)
        }

        totals = sizes
            .filter { $0.value > 0 }
            .map { EcosystemTotal(ecosystem: $0.key, size: $0.value) }
            .sorted { $0.size != $1.size ? $0.size > $1.size : $0.ecosystem.name < $1.ecosystem.name }
        self.locations = locations
    }

    /// The path of the entry reached by `names` from the root, spelled the way
    /// the tree's rows spell it.
    static func path(_ rootPath: String, _ names: some Collection<String>) -> String {
        guard !names.isEmpty else { return rootPath }
        return (rootPath.hasSuffix("/") ? rootPath : rootPath + "/") + names.joined(separator: "/")
    }
}
