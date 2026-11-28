/// Tells which project folders git tracks. Some projects commit `vendor`,
/// `Pods` or a Yarn folder on purpose; those are not caches to delete.
enum GitTracking {
    /// Folder names projects commonly commit. Without git to ask, these are
    /// treated as tracked.
    static let commonlyCommitted: Set<String> = ["vendor", "Pods", "build"]
    static let timeout: Duration = .seconds(10)
    /// How many git processes run at once.
    static let concurrency = 4

    private enum State {
        case tracked, untracked
        /// git could not answer (timed out, refused the repository…).
        case unknown
    }

    /// The folders of `paths` to leave alone: those holding a file git
    /// tracks, and, where git cannot tell, those with a commonly committed name.
    static func excluded(_ paths: [String], context: CleanupContext) async -> Set<String> {
        guard let git = await context.runner.locate("git") else {
            return Set(paths.filter { commonlyCommitted.contains(name(of: $0)) })
        }
        return await withTaskGroup(of: (String, State).self) { group in
            var pending = paths.makeIterator()
            func addNext() {
                guard let path = pending.next() else { return }
                group.addTask { (path, await state(of: path, git: git, runner: context.runner)) }
            }
            for _ in 0..<concurrency { addNext() }

            var excluded = Set<String>()
            while let (path, state) = await group.next() {
                switch state {
                case .tracked: excluded.insert(path)
                case .untracked: break
                case .unknown: if commonlyCommitted.contains(name(of: path)) { excluded.insert(path) }
                }
                addNext()
            }
            return excluded
        }
    }

    /// `git ls-files -- <folder>` run from the project lists the tracked
    /// files inside the folder: nothing for an untracked or ignored folder.
    /// Outside any repository it fails with "not a git repository", which is
    /// as good as untracked; that case is mostly caught before running git.
    private static func state(of path: String, git: String, runner: any CommandRunning) async -> State {
        let project = parent(of: path)
        guard isInsideRepository(project) else { return .untracked }
        let result = await runner.run(
            git, arguments: ["-C", project, "ls-files", "-z", "--", name(of: path)], timeout: timeout
        )
        if result.succeeded {
            return result.standardOutput.isEmpty ? .untracked : .tracked
        }
        return result.standardError.contains("not a git repository") ? .untracked : .unknown
    }

    /// Whether `path` or a folder above it has a `.git` entry (a folder, or a
    /// file for worktrees and submodules).
    private static func isInsideRepository(_ path: String) -> Bool {
        var current = path
        while true {
            if EntryStat.of(PathUtilities.join(current, ".git")) != nil { return true }
            guard current != "/", !current.isEmpty else { return false }
            current = parent(of: current)
        }
    }

    private static func name(of path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    private static func parent(of path: String) -> String {
        let components = path.split(separator: "/").dropLast()
        return "/" + components.joined(separator: "/")
    }
}
