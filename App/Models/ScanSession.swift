import Foundation
import Observation
import VolumeCleanerCore

/// The scan of one volume or folder and the tree the user browses.
@MainActor @Observable
final class ScanSession {
    enum Phase: Equatable {
        case idle
        case scanning
        case finished
        case failed(String)
    }

    let rootPath: String
    let title: String
    let isVolume: Bool

    private(set) var phase = Phase.idle
    private(set) var root: FileNode?
    /// The expanded part of the tree, top to bottom.
    private(set) var rows: [TreeRow] = []
    private(set) var progress = ScanProgress()
    /// For a volume, its used space when the scan started, as the sidebar
    /// shows it; scan progress is measured against it. `nil` for folders.
    private(set) var expectedBytes: Int64?
    private(set) var duration: Duration?
    var selection = Set<TreeRow.ID>()
    /// Set when moving something to the Trash failed; shown as an alert.
    var trashError: String?
    /// Projects and rebuildable folders of `root`. Follows `root` a moment
    /// later, as it is worked out in the background; `nil` until then.
    private(set) var projects: ProjectIndex?
    /// Space per ecosystem in `root`, biggest first; empty until worked out.
    private(set) var ecosystemTotals: [EcosystemTotal] = []
    /// When set, the tree shows only the folders on the way to this
    /// ecosystem's rebuildable folders and known locations.
    private(set) var ecosystemFilter: Ecosystem?
    /// Suggestions drawn from `root`, biggest first. Follow `root` like
    /// `projects`; empty until worked out.
    private(set) var tips: [Tip] = []
    /// The tips each path is evidence of, to mark them in the tree.
    private(set) var tipsByPath: [String: [Tip]] = [:]
    /// A row `reveal(_:)` selected that the table should scroll to; the table
    /// clears it once it has.
    var scrollTarget: TreeRow.ID?
    /// Called whenever `projects` has been worked out again.
    var onAnalysis: (@MainActor () -> Void)?
    /// Which tips to work out. Changing it works them out again.
    var tipSettings: TipSettings {
        didSet {
            if tipSettings != oldValue {
                updateTips(settling: true)
            }
        }
    }

    private let options: ScanOptions
    private let markers: [String: CleanupTarget]
    private let kept: [String: CleanupTarget]
    private var expanded = Set<String>()
    private var analysis: ScanAnalysis?
    /// Identifies the latest analysis so an older one cannot deliver late.
    private var analysisID = 0
    /// Identifies the latest tip computation, for the same reason.
    private var tipsID = 0
    /// Under a filter: its rebuildable folders and known locations, the
    /// folders that contain them, and what is expanded (kept apart from
    /// `expanded` so clearing the filter brings the previous tree back).
    private var filterLocations = Set<String>()
    private var filterAncestors = Set<String>()
    private var filterExpanded = Set<String>()
    /// Per folder, how many entries are shown (when more than one page).
    private var limits: [String: Int] = [:]
    private var loading = Set<String>()
    private var scanTask: Task<Void, Never>?
    /// Identifies the current scan so a stopped one cannot deliver late.
    private var scanID = 0

    init(
        rootPath: String, title: String, isVolume: Bool, options: ScanOptions, markers: [String: CleanupTarget],
        kept: [String: CleanupTarget], tipSettings: TipSettings
    ) {
        self.rootPath = rootPath
        self.title = title
        self.isVolume = isVolume
        self.options = options
        self.markers = markers
        self.kept = kept
        self.tipSettings = tipSettings
    }

    var isScanning: Bool { phase == .scanning }

    /// Size of what is selected, without counting nested selections twice.
    var selectedSize: Int64 {
        let selected = rows.filter { selection.contains($0.id) && $0.node != nil }
        return selected
            .filter { row in !selected.contains { row.path.hasPrefix($0.path + "/") } }
            .reduce(0) { $0 + $1.size }
    }

    // MARK: - Scanning

    func startScan() {
        scanTask?.cancel()
        scanID += 1
        let id = scanID
        let progress = ScanProgress()
        self.progress = progress
        expectedBytes = isVolume ? Volume.mounted().first { $0.path == rootPath }?.usedCapacity : nil
        phase = .scanning

        let scanner = DiskScanner(options: options)
        let path = rootPath
        scanTask = Task {
            let clock = ContinuousClock()
            let start = clock.now
            // Result's async initializer needs Swift 6.3; Xcode 26 builds the release.
            let result: Result<FileNode, any Error>
            do {
                result = .success(try await scanner.scan(path, progress: progress))
            } catch {
                result = .failure(error)
            }
            guard id == scanID else { return }
            switch result {
            case .success(let node):
                root = node
                duration = clock.now - start
                expanded = [rootPath]
                limits = [:]
                selection = []
                ecosystemFilter = nil
                updateFilter()
                phase = .finished
                rebuildRows()
                analyse()
            case .failure(is CancellationError):
                phase = root == nil ? .idle : .finished
            case .failure:
                phase = .failed(String(localized: "\(rootPath) could not be read."))
            }
        }
    }

    /// Stops waiting for the scan right away. The scan itself winds down in
    /// the background: it cannot be interrupted while macOS holds a folder
    /// back, for instance behind a permission prompt.
    func cancelScan() {
        guard isScanning else { return }
        scanTask?.cancel()
        scanID += 1
        // A stopped rescan leaves the previous result on screen.
        phase = root == nil ? .idle : .finished
    }

    // MARK: - Browsing

    /// Expands or collapses a folder; on a "more items" row, shows the next page.
    func toggle(_ id: TreeRow.ID) {
        guard let row = rows.first(where: { $0.id == id }) else { return }
        switch row.kind {
        case .unlistedFiles:
            return
        case .moreItems:
            limits[row.path, default: Design.pageSize] += Design.pageSize
            rebuildRows()
        case .node:
            setExpanded(!row.isExpanded, row: row)
        }
    }

    /// Filters the tree by `ecosystem`, or shows everything again when it
    /// already is.
    func toggleFilter(_ ecosystem: Ecosystem) {
        ecosystemFilter = ecosystemFilter == ecosystem ? nil : ecosystem
        filterExpanded = []
        updateFilter()
        rebuildRows()
        let visible = Set(rows.map(\.id))
        selection.formIntersection(visible)
    }

    func setExpanded(_ isExpanded: Bool, ids: Set<TreeRow.ID>) {
        for row in rows where ids.contains(row.id) && row.node != nil {
            setExpanded(isExpanded, row: row)
        }
    }

    /// Shows `path` in the tree and selects it: clears the ecosystem filter,
    /// opens every folder above it and pages far enough to list it. When the
    /// tree does not hold it (inside a folder stored without its contents),
    /// selects the closest folder above it that it does hold.
    func reveal(_ path: String) {
        guard let root, path == rootPath || path.hasPrefix(childPrefix(of: rootPath)) else { return }
        if ecosystemFilter != nil {
            ecosystemFilter = nil
            updateFilter()
        }
        var components = relativeComponents(of: path)
        while !components.isEmpty, root.descendant(at: components) == nil {
            components.removeLast()
        }
        var node = root
        var current = rootPath
        for component in components {
            guard let index = node.children.firstIndex(where: { $0.name == component }) else { break }
            expanded.insert(current)
            if index >= limits[current] ?? Design.pageSize {
                limits[current] = (index / Design.pageSize + 1) * Design.pageSize
            }
            node = node.children[index]
            current = childPrefix(of: current) + component
        }
        rebuildRows()
        selection = [current]
        scrollTarget = current
    }

    private func setExpanded(_ isExpanded: Bool, row: TreeRow) {
        guard row.isExpandable, row.isExpanded != isExpanded, let node = row.node else { return }
        if !isExpanded {
            setExpansion(false, path: row.path)
            rebuildRows()
        } else if node.flags.contains(.detailOmitted) {
            loadDetail(of: row.path)
        } else {
            setExpansion(true, path: row.path)
            rebuildRows()
        }
    }

    /// Expansion is tracked apart while the tree is filtered.
    private func isExpanded(_ path: String) -> Bool {
        ecosystemFilter == nil ? expanded.contains(path) : filterExpanded.contains(path)
    }

    private func setExpansion(_ isExpanded: Bool, path: String) {
        if ecosystemFilter == nil {
            if isExpanded { expanded.insert(path) } else { expanded.remove(path) }
        } else {
            if isExpanded { filterExpanded.insert(path) } else { filterExpanded.remove(path) }
        }
    }

    /// Small folders are stored without their contents; scan one in full the
    /// first time it is opened.
    private func loadDetail(of path: String) {
        guard loading.insert(path).inserted else { return }
        rebuildRows()
        Task {
            let node = try? await DiskScanner(options: .fullDetail).scan(path)
            loading.remove(path)
            if let node {
                replace(path, with: node)
                setExpansion(true, path: path)
            }
            rebuildRows()
            if node != nil {
                analyse()
            }
        }
    }

    // MARK: - Changing the tree

    /// Moves the selected entries to the Trash and takes them out of the tree.
    func moveToTrash(_ ids: Set<TreeRow.ID>) {
        let selected = rows.filter { ids.contains($0.id) && $0.node != nil && $0.depth > 0 }
        let paths = selected.map(\.path).filter { path in
            !selected.contains { path.hasPrefix($0.path + "/") }
        }
        var failures: [String] = []
        for path in paths {
            do {
                try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
                replace(path, with: nil)
            } catch {
                failures.append(error.localizedDescription)
            }
        }
        selection = []
        rebuildRows()
        if paths.count > failures.count {
            analyse()
        }
        if !failures.isEmpty {
            trashError = failures.joined(separator: "\n")
        }
    }

    /// Measures `paths` again after something outside the tree changed them
    /// (a cleanup), updating every size above them.
    func refresh(paths: [String]) async {
        let prefix = rootPath == "/" ? "/" : rootPath + "/"
        for path in paths where path.hasPrefix(prefix) {
            guard let root else { return }
            // The location may sit inside a folder stored without contents;
            // refresh the closest ancestor the tree does have.
            var components = relativeComponents(of: path)
            while !components.isEmpty, root.descendant(at: components) == nil {
                components.removeLast()
            }
            guard !components.isEmpty else { continue }
            let existing = prefix + components.joined(separator: "/")
            let node = try? await DiskScanner(options: options).scan(existing)
            replace(existing, with: node)
        }
        rebuildRows()
        analyse()
    }

    private func replace(_ path: String, with node: FileNode?) {
        let components = relativeComponents(of: path)
        guard let root, let name = components.last else { return }
        self.root = root.replacingDescendant(at: components[...], with: node?.renamed(name))
    }

    private func relativeComponents(of path: String) -> [String] {
        path.dropFirst(rootPath.count).split(separator: "/").map(String.init)
    }

    /// `path` followed by a slash, the way the tree's rows spell children.
    private func childPrefix(of path: String) -> String {
        path.hasSuffix("/") ? path : path + "/"
    }

    // MARK: - Ecosystems

    /// Works out the projects and ecosystems of the current root in the
    /// background, then publishes them unless the root changed again meanwhile.
    private func analyse() {
        analysisID += 1
        tipsID += 1
        let id = analysisID
        let tipsID = tipsID
        guard let root else {
            apply(nil)
            applyTips([])
            return
        }
        let rootPath = rootPath
        let markers = markers
        let settings = tipSettings
        Task {
            let (analysis, tips) = await Task.detached(priority: .userInitiated) {
                let analysis = ScanAnalysis(root: root, rootPath: rootPath, markers: markers)
                let input = TipInput(
                    root: root, rootPath: rootPath, projects: analysis.projects, environment: settings.environment
                )
                return (analysis, TipEngine.tips(for: input, kinds: settings.kinds))
            }.value
            guard id == analysisID else { return }
            apply(analysis)
            if tipsID == self.tipsID {
                applyTips(tips)
            } else {
                // The settings changed meanwhile.
                updateTips(settling: false)
            }
        }
    }

    /// Works out the tips of the current analysis again, after the tip
    /// settings changed. `settling` waits a moment first so a run of quick
    /// changes (a stepper held down) leads to one computation.
    private func updateTips(settling: Bool) {
        tipsID += 1
        let id = tipsID
        let analysisID = analysisID
        // Without an analysis yet, the one under way picks up the change.
        guard let root, let projects = analysis?.projects else { return }
        let rootPath = rootPath
        let settings = tipSettings
        Task {
            if settling {
                try? await Task.sleep(for: .milliseconds(300))
                guard id == tipsID else { return }
            }
            let tips = await Task.detached(priority: .userInitiated) {
                let input = TipInput(root: root, rootPath: rootPath, projects: projects, environment: settings.environment)
                return TipEngine.tips(for: input, kinds: settings.kinds)
            }.value
            guard id == tipsID, analysisID == self.analysisID else { return }
            applyTips(tips)
        }
    }

    private func applyTips(_ tips: [Tip]) {
        self.tips = tips
        var byPath: [String: [Tip]] = [:]
        for tip in tips {
            for evidence in tip.evidence {
                byPath[evidence.path, default: []].append(tip)
            }
        }
        tipsByPath = byPath
    }

    private func apply(_ analysis: ScanAnalysis?) {
        self.analysis = analysis
        projects = analysis?.projects
        onAnalysis?()
        ecosystemTotals = analysis?.totals ?? []
        let wasFiltered = ecosystemFilter != nil
        if let ecosystemFilter, !ecosystemTotals.contains(where: { $0.ecosystem == ecosystemFilter }) {
            // Nothing of it is left: show the whole tree again.
            self.ecosystemFilter = nil
        }
        let previousAncestors = filterAncestors
        updateFilter()
        if wasFiltered {
            // Keep what the user collapsed; open the way to what is new.
            filterExpanded.formUnion(filterAncestors.subtracting(previousAncestors))
            rebuildRows()
            selection.formIntersection(Set(rows.map(\.id)))
        }
    }

    /// Recomputes the paths the filter shows; when nothing is expanded yet
    /// (a newly set filter), expands the way down to them.
    private func updateFilter() {
        guard let ecosystemFilter, let locations = analysis?.locations[ecosystemFilter] else {
            filterLocations = []
            filterAncestors = []
            filterExpanded = []
            return
        }
        let isNew = filterExpanded.isEmpty
        var ancestors = Set<String>()
        for location in locations {
            ancestors.insert(rootPath)
            let components = location.dropFirst(rootPath.count).split(separator: "/").map(String.init)
            var path = rootPath
            for component in components.dropLast() {
                path = path == "/" ? "/" + component : path + "/" + component
                ancestors.insert(path)
            }
        }
        filterLocations = Set(locations)
        filterAncestors = ancestors.subtracting(filterLocations)
        if isNew {
            filterExpanded = ancestors.union([rootPath])
        }
    }

    // MARK: - Rows

    private func rebuildRows() {
        guard let root else {
            rows = []
            return
        }
        var result: [TreeRow] = []

        /// `inherited`: the ecosystem of the rebuildable folder or known
        /// location above. `isFiltered`: under a filter, and not yet inside one
        /// of its locations, so only the way to them is listed.
        func visit(
            _ node: FileNode, name: String, path: String, depth: Int, parentSize: Int64,
            inherited: Ecosystem?, isFiltered: Bool
        ) {
            let isExpanded = self.isExpanded(path)
            let marker = markers[path]
            let keptBy = kept[path]
            result.append(TreeRow(
                id: path,
                kind: .node(node),
                name: name,
                path: path,
                depth: depth,
                size: node.size,
                share: parentSize > 0 ? Double(node.size) / Double(parentSize) : 0,
                fileCount: node.fileCount,
                modified: node.modified > 0 ? Date(timeIntervalSince1970: Double(node.modified)) : nil,
                isExpanded: isExpanded,
                isLoading: loading.contains(path),
                marker: marker,
                inheritedEcosystem: keptBy == nil ? inherited : nil,
                keptBy: keptBy
            ))
            guard isExpanded else { return }

            let childInherited = keptBy == nil ? node.rebuildable ?? marker?.ecosystem ?? inherited : nil
            let childFiltered = isFiltered && !filterLocations.contains(path)
            let limit = limits[path] ?? Design.pageSize
            let base = path == "/" ? "/" : path + "/"
            let children = childFiltered
                ? node.children.filter { child in
                    let childPath = base + child.name
                    return filterAncestors.contains(childPath) || filterLocations.contains(childPath)
                }
                : node.children
            for child in children.prefix(limit) {
                visit(
                    child, name: child.name, path: base + child.name, depth: depth + 1, parentSize: node.size,
                    inherited: childInherited, isFiltered: childFiltered
                )
            }
            if node.unlistedFileCount > 0, !childFiltered {
                result.append(syntheticRow(
                    .unlistedFiles, suffix: "#small-files",
                    name: String(localized: "\(node.unlistedFileCount) smaller files"),
                    path: path, depth: depth + 1, size: node.unlistedFileSize,
                    fileCount: node.unlistedFileCount, parentSize: node.size
                ))
            }
            if children.count > limit {
                let hidden = children.dropFirst(limit)
                result.append(syntheticRow(
                    .moreItems, suffix: "#more",
                    name: String(localized: "Show more (\(hidden.count) smaller items)"),
                    path: path, depth: depth + 1, size: hidden.reduce(0) { $0 + $1.size },
                    fileCount: hidden.reduce(0) { $0 + $1.fileCount }, parentSize: node.size
                ))
            }
        }

        visit(
            root, name: title, path: rootPath, depth: 0, parentSize: root.size,
            inherited: nil, isFiltered: ecosystemFilter != nil
        )
        rows = result
    }

    private func syntheticRow(
        _ kind: TreeRow.Kind, suffix: String, name: String, path: String, depth: Int,
        size: Int64, fileCount: Int, parentSize: Int64
    ) -> TreeRow {
        TreeRow(
            id: path + suffix, kind: kind, name: name, path: path, depth: depth, size: size,
            share: parentSize > 0 ? Double(size) / Double(parentSize) : 0,
            fileCount: fileCount, modified: nil, isExpanded: false, isLoading: false, marker: nil,
            inheritedEcosystem: nil, keptBy: nil
        )
    }
}
