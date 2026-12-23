import Foundation
import Observation
import VolumeCleanerCore

/// Sizes of the known cleanup locations and the cleanups run on them.
@MainActor @Observable
final class CleanupModel {
    private static let unusedDaysKey = "unusedDays"

    let targets = CleanupCatalog.all

    /// Days without use before a conservative clean removes something.
    var unusedDays: Int {
        didSet {
            guard unusedDays != oldValue else { return }
            UserDefaults.standard.set(unusedDays, forKey: Self.unusedDaysKey)
            refreshAll()
        }
    }

    /// Also list locations that do not exist on this Mac.
    var showsMissing = false

    private(set) var statuses: [String: TargetStatus] = [:]
    private(set) var running: [String: CleanupMode] = [:]
    private(set) var reports: [String: CleanupReport] = [:]
    private(set) var isRefreshing = false

    /// The dependency and build folders of the projects that finished scans
    /// found, or `nil` when they found none worth cleaning.
    private(set) var projectTarget: CleanupTarget?
    /// The projects `projectTarget` is made of, biggest first.
    private(set) var projectCandidates: [ProjectCleanupCandidate] = []
    /// The scanned locations those projects come from, in sidebar order.
    private(set) var projectLocations: [String] = []

    private var refreshTask: Task<Void, Never>?
    /// The user projects of every finished scan, without repeats.
    private var projects: [DetectedProject] = []
    private var projectsTask: Task<Void, Never>?
    private var projectMeasureTask: Task<Void, Never>?

    init() {
        let stored = UserDefaults.standard.integer(forKey: Self.unusedDaysKey)
        unusedDays = stored > 0 ? stored : 30
    }

    var context: CleanupContext {
        CleanupContext(unusedDays: unusedDays)
    }

    func targets(in category: CleanupCategory) -> [CleanupTarget] {
        let candidates = category == .projects ? [projectTarget].compactMap { $0 } : targets
        return candidates.filter { target in
            guard target.category == category else { return false }
            return showsMissing || statuses[target.id]?.isPresent != false
        }
    }

    /// The projects a cleanup of `projectTarget` in `mode` empties, biggest first.
    func projectCandidates(for mode: CleanupMode) -> [ProjectCleanupCandidate] {
        switch mode {
        case .full: projectCandidates
        case .conservative: projectCandidates.filter { $0.isDormant(in: context) }
        }
    }

    /// Whether the catalog's locations have been (or are being) measured. The
    /// project entry measures itself as soon as scans find projects.
    var hasMeasuredCatalog: Bool {
        isRefreshing || targets.contains { statuses[$0.id] != nil }
    }

    /// What cleaning every location in `mode` would free, as far as it is known.
    func reclaimable(_ mode: CleanupMode) -> Int64 {
        statuses.values.reduce(0) { $0 + ($1.estimate(for: mode).bytes ?? 0) }
    }

    /// The measured locations of each category, by absolute path.
    var measuredSizes: [CleanupCategory: [String: Int64]] {
        var sizes: [CleanupCategory: [String: Int64]] = [:]
        for target in targets + [projectTarget].compactMap({ $0 }) {
            guard let status = statuses[target.id] else { continue }
            sizes[target.category, default: [:]].merge(status.sizes) { max($0, $1) }
        }
        return sizes
    }

    /// Measures every location again. Results arrive one by one.
    func refreshAll() {
        refreshTask?.cancel()
        isRefreshing = true
        let engine = CleanupEngine(context: context)
        let targets = targets
        refreshTask = Task {
            // Settles rapid changes of the unused limit into one measurement.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            // Its conservative plan depends on the unused limit.
            rebuildProjectTarget()
            await withTaskGroup(of: (String, TargetStatus).self) { group in
                for target in targets {
                    group.addTask { (target.id, await engine.status(of: target)) }
                }
                for await (id, status) in group where !Task.isCancelled {
                    statuses[id] = status
                }
            }
            if !Task.isCancelled {
                isRefreshing = false
            }
        }
    }

    /// Cleans one location, then measures it again so its numbers are current.
    func clean(_ target: CleanupTarget, mode: CleanupMode) async {
        guard running[target.id] == nil else { return }
        running[target.id] = mode
        let engine = CleanupEngine(context: context)
        reports[target.id] = await engine.clean(target, mode: mode)
        statuses[target.id] = await engine.status(of: target)
        running[target.id] = nil
    }

    // MARK: - Project dependencies

    /// Takes the user projects of the finished scans. When they changed (a
    /// scan finished, a tree changed after a cleanup), works out again which
    /// folders qualify, which asks git, then measures them.
    func updateProjects(from sources: [ProjectSource]) {
        var seen = Set<String>()
        // A volume scan and a folder scan can find the same project.
        let projects = sources.flatMap(\.projects).filter { seen.insert($0.path).inserted }
        projectLocations = sources.filter { !$0.projects.isEmpty }.map(\.title)
        guard projects != self.projects else { return }
        self.projects = projects

        projectsTask?.cancel()
        let context = context
        projectsTask = Task {
            // Scans finishing together or a run of tree changes settle into one update.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let candidates = await ProjectDependencies.candidates(for: projects, context: context)
            guard !Task.isCancelled else { return }
            projectCandidates = candidates
            rebuildProjectTarget()
        }
    }

    /// Builds the project entry from the current candidates and unused limit,
    /// then measures it.
    private func rebuildProjectTarget() {
        let id = ProjectDependencies.id
        if let target = ProjectDependencies.target(for: projectCandidates, context: context) {
            projectTarget = target
        } else if projects.isEmpty || reports[id] == nil {
            // Kept after a cleanup that emptied everything, so its result stays in view.
            projectTarget = nil
        }
        projectMeasureTask?.cancel()
        guard let target = projectTarget else {
            statuses[id] = nil
            return
        }
        let engine = CleanupEngine(context: context)
        projectMeasureTask = Task {
            let status = await engine.status(of: target)
            guard !Task.isCancelled, running[id] == nil else { return }
            statuses[id] = status
        }
    }
}
