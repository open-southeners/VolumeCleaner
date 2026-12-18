import AppKit
import Observation
import VolumeCleanerCore

/// Top-level state: the volumes and folders that can be scanned, their scans,
/// and the cleanup section.
@MainActor @Observable
final class AppModel {
    private static let foldersKey = "folders"

    private(set) var volumes: [Volume] = []
    /// Folders the user added to scan on their own.
    private(set) var folders: [String]
    private(set) var sessions: [String: ScanSession] = [:]
    var selection: SidebarItem?
    private(set) var hasFullDiskAccess = FullDiskAccess.isGranted
    /// Which tips every scan works out.
    var tipSettings: TipSettings {
        didSet {
            guard tipSettings != oldValue else { return }
            tipSettings.save()
            for session in sessions.values {
                session.tipSettings = tipSettings
            }
        }
    }
    /// A tip the Tips screen should bring into view; it clears this once it has.
    var highlightedTip: TipReference?

    let cleanup = CleanupModel()

    /// Known cleanup locations by absolute path, to mark them in the tree.
    private let markers: [String: CleanupTarget]
    /// Entries inside known locations that their cleanups never remove, by
    /// absolute path, with the location they belong to.
    private let kept: [String: CleanupTarget]

    init() {
        let context = CleanupContext()
        var markers: [String: CleanupTarget] = [:]
        var kept: [String: CleanupTarget] = [:]
        for target in CleanupCatalog.all {
            for path in target.paths {
                markers[context.expand(path)] = target
            }
            let plans = [target.full] + (target.conservative.map { [$0] } ?? [])
            for step in plans.flatMap(\.steps) {
                let operations: [FileOperation] = switch step {
                case .run(_, let otherwise): otherwise
                case .files(let operation): [operation]
                }
                for operation in operations {
                    let folder = context.expand(operation.path)
                    for name in operation.kept {
                        kept[folder.hasSuffix("/") ? folder + name : folder + "/" + name] = target
                    }
                }
            }
        }
        self.markers = markers
        self.kept = kept
        tipSettings = TipSettings.load()

        folders = UserDefaults.standard.stringArray(forKey: Self.foldersKey) ?? []
        for folder in folders {
            sessions[folder] = makeSession(path: folder, title: (folder as NSString).lastPathComponent, isVolume: false, options: ScanOptions())
        }
        reloadVolumes()
        selection = volumes.first.map { .location($0.path) }
    }

    func volume(at path: String) -> Volume? {
        volumes.first { $0.path == path }
    }

    /// Reads the mounted volumes again, keeping the scans of those still there.
    func reloadVolumes() {
        volumes = Volume.mounted()
        for volume in volumes where sessions[volume.path] == nil {
            sessions[volume.path] = makeSession(path: volume.path, title: volume.name, isVolume: true, options: .forVolume(at: volume.path))
        }
        let known = Set(volumes.map(\.path)).union(folders)
        let removed = sessions.keys.filter { !known.contains($0) }
        for path in removed {
            sessions[path]?.cancelScan()
            sessions[path] = nil
        }
        if !removed.isEmpty {
            updateProjectCleanup()
        }
        if case .location(let path) = selection, sessions[path] == nil {
            selection = volumes.first.map { .location($0.path) }
        }
    }

    /// Keeps the volume list current until the calling task is cancelled.
    func observeVolumeChanges() async {
        let center = NSWorkspace.shared.notificationCenter
        let names = [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification]
        let (changes, continuation) = AsyncStream.makeStream(of: Void.self)
        let observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                continuation.yield()
            }
        }
        defer { observers.forEach(center.removeObserver) }

        for await _ in changes {
            reloadVolumes()
        }
    }

    func recheckFullDiskAccess() {
        hasFullDiskAccess = FullDiskAccess.isGranted
    }

    // MARK: - Folders

    func addFolder(_ url: URL) {
        let path = url.path
        if sessions[path] == nil {
            folders.append(path)
            UserDefaults.standard.set(folders, forKey: Self.foldersKey)
            sessions[path] = makeSession(path: path, title: url.lastPathComponent, isVolume: false, options: ScanOptions())
        }
        selection = .location(path)
        sessions[path]?.startScan()
    }

    func removeFolder(_ path: String) {
        folders.removeAll { $0 == path }
        UserDefaults.standard.set(folders, forKey: Self.foldersKey)
        reloadVolumes()
    }

    // MARK: - Cleanup

    /// Cleans a known location and brings every open scan up to date. Each
    /// scan measures the changed folders again and then works out its
    /// projects and tips once, which also updates the project cleanup.
    func clean(_ target: CleanupTarget, mode: CleanupMode) async {
        await cleanup.clean(target, mode: mode)
        let paths = changedPaths(target, mode: mode).map(cleanup.context.expand)
        for session in sessions.values {
            await session.refresh(paths: paths)
        }
        volumes = Volume.mounted()
    }

    /// Where a cleanup may have changed something. For a catalog entry, all
    /// its locations (its tool's command can touch any of them). For the
    /// project entry, only the folders the mode empties: the rest can be
    /// hundreds of big folders that did not change, and the emptied ones are
    /// quick to measure again.
    private func changedPaths(_ target: CleanupTarget, mode: CleanupMode) -> [String] {
        guard target.id == ProjectDependencies.id else { return target.paths }
        return (target.plan(for: mode)?.steps ?? []).flatMap { step -> [String] in
            switch step {
            case .files(let operation): [operation.path]
            case .run(_, let otherwise): otherwise.map(\.path)
            }
        }
    }

    /// Hands the user projects of every analysed scan to the project cleanup.
    private func updateProjectCleanup() {
        let home = NSHomeDirectory()
        let sources = orderedSessions.compactMap { session in
            session.projects.map {
                ProjectSource(
                    title: session.title,
                    projects: UserProjects.select(from: $0, rootPath: session.rootPath, home: home)
                )
            }
        }
        cleanup.updateProjects(from: sources)
    }

    // MARK: - Tips

    /// Scans in sidebar order, volumes first.
    var orderedSessions: [ScanSession] {
        (volumes.map(\.path) + folders).compactMap { sessions[$0] }
    }

    /// Tips of every scanned location together.
    var tipCount: Int {
        sessions.values.reduce(0) { $0 + $1.tips.count }
    }

    /// Opens the Tips screen, scrolled to `tip` when given.
    func showTips(_ tip: TipReference? = nil) {
        highlightedTip = tip
        selection = .tips
    }

    /// Opens the location's tree with `path` selected.
    func showInTree(_ path: String, in session: ScanSession) {
        session.reveal(path)
        selection = .location(session.rootPath)
    }

    private func makeSession(path: String, title: String, isVolume: Bool, options: ScanOptions) -> ScanSession {
        let session = ScanSession(
            rootPath: path, title: title, isVolume: isVolume, options: options, markers: markers, kept: kept, tipSettings: tipSettings
        )
        session.onAnalysis = { [weak self] in
            self?.updateProjectCleanup()
        }
        return session
    }
}
