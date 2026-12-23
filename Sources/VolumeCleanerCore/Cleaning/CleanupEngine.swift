import Foundation

/// What a cleanup in one mode would free.
public enum CleanupEstimate: Sendable, Equatable {
    /// The target has no plan for this mode.
    case unavailable
    /// The owning tool decides what goes and cannot say in advance.
    case unknown
    case bytes(Int64)

    public var bytes: Int64? {
        if case .bytes(let value) = self { value } else { nil }
    }
}

/// Current state of a cleanup target on this machine.
public struct TargetStatus: Sendable, Equatable {
    /// Whether any of its locations exists.
    public var isPresent: Bool
    /// Size of each location that exists, by its real absolute path.
    public var sizes: [String: Int64]
    /// Where the owning tool is installed, if it is.
    public var toolPath: String?
    public var conservative: CleanupEstimate
    public var full: CleanupEstimate

    public var totalSize: Int64 {
        sizes.values.reduce(0, +)
    }

    public func estimate(for mode: CleanupMode) -> CleanupEstimate {
        switch mode {
        case .conservative: conservative
        case .full: full
        }
    }
}

public struct StepOutcome: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        case done, skipped, failed
        /// Dry run: what would have happened.
        case planned
    }

    public var description: String
    public var status: Status
    /// Tool output or failure details.
    public var detail: String
}

public struct CleanupReport: Sendable, Equatable {
    public var targetID: String
    public var mode: CleanupMode
    /// Measured: size of the target's locations before minus after.
    public var freedBytes: Int64
    public var steps: [StepOutcome]

    public var succeeded: Bool {
        !steps.contains { $0.status == .failed }
    }
}

/// Measures cleanup targets and cleans them.
public struct CleanupEngine: Sendable {
    public let context: CleanupContext

    public init(context: CleanupContext = CleanupContext()) {
        self.context = context
    }

    // MARK: - Measuring

    public func status(of target: CleanupTarget) async -> TargetStatus {
        let paths = target.paths.map(context.expand)
        let existing = paths.filter { EntryStat.of($0) != nil }
        var toolPath: String?
        if let tool = target.tool {
            toolPath = await context.runner.locate(tool)
        }
        // Walking a big cache is the expensive part, and the total and both
        // estimates usually look at the same folders: remember each walk.
        var totals: [String: Int64] = [:]
        let conservative = await estimate(target.conservative, totals: &totals)
        let full = await estimate(target.full, totals: &totals)
        var sizes: [String: Int64] = [:]
        for path in existing {
            sizes[PathUtilities.resolve(path)] = total(of: path, totals: &totals)
        }
        return TargetStatus(
            isPresent: !existing.isEmpty,
            sizes: sizes,
            toolPath: toolPath,
            conservative: conservative,
            full: full
        )
    }

    private func estimate(_ plan: CleanupPlan?, totals: inout [String: Int64]) async -> CleanupEstimate {
        guard let plan else { return .unavailable }
        if let ask = plan.estimate, let bytes = await ask(context) {
            return .bytes(bytes)
        }
        // No answer from the tool: measure what the file operations (or the
        // fallbacks of the commands) would delete.
        let operations = plan.steps.flatMap { step -> [FileOperation] in
            switch step {
            case .run(_, let otherwise): otherwise
            case .files(let operation): [operation]
            }
        }
        guard !operations.isEmpty else { return .unknown }
        var bytes: Int64 = 0
        for operation in operations {
            bytes += measure(operation, totals: &totals)
        }
        return .bytes(bytes)
    }

    private func measure(_ operation: FileOperation, totals: inout [String: Int64]) -> Int64 {
        let path = context.expand(operation.path)
        switch operation {
        case .removeContents(_, let kept) where kept.isEmpty:
            // The folder itself stays, so leave its own entry out.
            return max(0, total(of: path, totals: &totals) - (EntryStat.of(path)?.allocated ?? 0))
        case .removeContents(_, let kept):
            // Everything directly inside counts as unused, except what is kept.
            let result = DiskUsage.sweep(path, unit: .items(depth: 1), unusedBefore: .max, delete: false, except: kept)
            totals[path] = result.total
            return result.unused
        case .removeUnused(_, let unit, let kept):
            let result = DiskUsage.sweep(path, unit: unit, unusedBefore: context.unusedCutoff, delete: false, except: kept)
            totals[path] = result.total
            return result.unused
        case .removeItems(_, let depth, let kept):
            let result = DiskUsage.sweep(path, unit: .items(depth: depth), unusedBefore: .max, delete: false, except: kept)
            totals[path] = result.total
            return result.unused
        case .removeRebuildable:
            // A folder the cleanup would skip frees nothing.
            guard FileRemover.rebuildableProblem(path, home: context.home) == nil else { return 0 }
            return max(0, total(of: path, totals: &totals) - (EntryStat.of(path)?.allocated ?? 0))
        }
    }

    private func total(of path: String, totals: inout [String: Int64]) -> Int64 {
        if let known = totals[path] { return known }
        let size = DiskUsage.size(of: path)
        totals[path] = size
        return size
    }

    // MARK: - Describing

    /// One line per step, in the words shown to the user before confirming.
    public func describe(_ plan: CleanupPlan) -> [String] {
        plan.steps.map(describe)
    }

    private func describe(_ step: CleanupStep) -> String {
        switch step {
        case .files(let operation):
            describe(operation)
        case .run(let command, let otherwise):
            if otherwise.isEmpty {
                commandLine(command)
            } else {
                // The fallbacks are separate steps, each described on its own.
                localized("\(commandLine(command))  (without \(command.tool): \(otherwise.map(describe).joined(separator: "; ")))")
            }
        }
    }

    private func describe(_ operation: FileOperation) -> String {
        let days = context.unusedDays
        // File names, not text: they stay as they are in every language.
        let kept = operation.kept.sorted().joined(separator: ", ")
        switch operation {
        case .removeContents(let path, let except) where except.isEmpty:
            return localized("Delete everything in \(path)")
        case .removeContents(let path, _):
            return localized("Delete everything in \(path), except \(kept)")
        case .removeUnused(let path, .files, let except) where except.isEmpty:
            return localized("Delete files in \(path) not used in the last \(days) days")
        case .removeUnused(let path, .files, _):
            return localized("Delete files in \(path) not used in the last \(days) days, except \(kept)")
        case .removeUnused(let path, .items, let except) where except.isEmpty:
            return localized("Delete items in \(path) not used in the last \(days) days")
        case .removeUnused(let path, .items, _):
            return localized("Delete items in \(path) not used in the last \(days) days, except \(kept)")
        case .removeItems(let path, _, let except) where except.isEmpty:
            return localized("Delete everything in \(path)")
        case .removeItems(let path, _, _):
            return localized("Delete everything in \(path), except \(kept)")
        case .removeRebuildable(let path):
            return localized("Delete the contents of \(path)")
        }
    }

    private func commandLine(_ command: ToolCommand) -> String {
        ([command.tool] + context.resolve(command.arguments)).joined(separator: " ")
    }

    // MARK: - Cleaning

    /// Cleans `target`. With `dryRun` nothing is run or deleted and every step
    /// comes back as `.planned`.
    public func clean(_ target: CleanupTarget, mode: CleanupMode, dryRun: Bool = false) async -> CleanupReport {
        guard let plan = target.plan(for: mode) else {
            let description = switch mode {
            case .conservative: localized("No unused cleanup exists for \(target.name)")
            case .full: localized("No full cleanup exists for \(target.name)")
            }
            let outcome = StepOutcome(description: description, status: .skipped, detail: "")
            return CleanupReport(targetID: target.id, mode: mode, freedBytes: 0, steps: [outcome])
        }
        if dryRun {
            let steps = describe(plan).map { StepOutcome(description: $0, status: .planned, detail: "") }
            return CleanupReport(targetID: target.id, mode: mode, freedBytes: 0, steps: steps)
        }

        let paths = target.paths.map(context.expand)
        let before = paths.reduce(0) { $0 + DiskUsage.size(of: $1) }

        var outcomes: [StepOutcome] = []
        for step in plan.steps {
            switch step {
            case .files(let operation):
                outcomes.append(perform(operation))
            case .run(let command, let otherwise):
                outcomes += await run(command, otherwise: otherwise)
            }
        }

        let after = paths.reduce(0) { $0 + DiskUsage.size(of: $1) }
        return CleanupReport(targetID: target.id, mode: mode, freedBytes: max(0, before - after), steps: outcomes)
    }

    private func run(_ command: ToolCommand, otherwise: [FileOperation]) async -> [StepOutcome] {
        let line = commandLine(command)
        guard let executable = await context.runner.locate(command.tool) else {
            if otherwise.isEmpty {
                return [StepOutcome(description: line, status: .skipped, detail: localized("\(command.tool) is not installed"))]
            }
            return otherwise.map(perform)
        }

        let result = await context.runner.run(
            executable, arguments: context.resolve(command.arguments), timeout: .seconds(900)
        )
        if result.succeeded {
            return [StepOutcome(description: line, status: .done, detail: result.combinedOutput)]
        }
        let failure = StepOutcome(description: line, status: otherwise.isEmpty ? .failed : .skipped, detail: result.combinedOutput)
        return [failure] + otherwise.map(perform)
    }

    private func perform(_ operation: FileOperation) -> StepOutcome {
        let description = describe(operation)
        let path = context.expand(operation.path)
        if case .removeRebuildable = operation, let problem = FileRemover.rebuildableProblem(path, home: context.home) {
            // The plan comes from a scan that may be hours old.
            return StepOutcome(description: description, status: .skipped, detail: problem)
        }
        do {
            try FileRemover.validate(path, home: context.home)
        } catch {
            return StepOutcome(description: description, status: .failed, detail: "\(error)")
        }
        guard EntryStat.of(path) != nil else {
            return StepOutcome(description: description, status: .skipped, detail: localized("Not found"))
        }

        let failures: [String]
        switch operation {
        case .removeContents(_, let kept):
            failures = FileRemover.removeContents(of: PathUtilities.resolve(path), except: kept)
        case .removeRebuildable:
            failures = FileRemover.removeContents(of: PathUtilities.resolve(path))
        case .removeUnused(_, let unit, let kept):
            failures = DiskUsage.sweep(path, unit: unit, unusedBefore: context.unusedCutoff, delete: true, except: kept).failures
        case .removeItems(_, let depth, let kept):
            failures = DiskUsage.sweep(path, unit: .items(depth: depth), unusedBefore: .max, delete: true, except: kept).failures
        }
        if failures.isEmpty {
            return StepOutcome(description: description, status: .done, detail: "")
        }
        // A cache in use can hold on to a few files; report without drowning the user.
        let shown = failures.prefix(5).joined(separator: "\n")
        let more = failures.count > 5 ? "\n" + localized("… and \(failures.count - 5) more") : ""
        return StepOutcome(description: description, status: .failed, detail: shown + more)
    }
}
