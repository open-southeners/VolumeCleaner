/// How aggressively a location is cleaned.
public enum CleanupMode: String, Sendable, CaseIterable, Codable {
    /// Only what has not been used for a while.
    case conservative
    /// Everything that can be regenerated or downloaded again.
    case full

    /// The mode's name as users see it. The conservative mode is shown as
    /// "Unused" because that is what it checks.
    public var title: String {
        switch self {
        case .conservative: localized("Unused")
        case .full: localized("Full")
        }
    }
}

public enum CleanupCategory: String, Sendable, CaseIterable {
    /// Built from scan results rather than the catalog; listed first.
    case projects = "Projects"
    case packageManagers = "Package managers"
    case buildTools = "Languages & build tools"
    case containers = "Containers"
    case xcode = "Xcode & simulators"
    case browsers = "Browser test runtimes"
    case aiAgents = "AI coding agents"
    case webBrowsers = "Web browsers"
    case system = "System"

    /// The category's name as users see it. The raw value stays as it is
    /// because it identifies the category.
    public var title: String {
        switch self {
        case .projects: localized("Projects")
        case .packageManagers: localized("Package managers")
        case .buildTools: localized("Languages & build tools")
        case .containers: localized("Containers")
        case .xcode: localized("Xcode & simulators")
        case .browsers: localized("Browser test runtimes")
        case .aiAgents: localized("AI coding agents")
        case .webBrowsers: localized("Web browsers")
        case .system: localized("System")
        }
    }
}

/// A command of the tool that owns a cache, e.g. `npm cache clean --force`.
public struct ToolCommand: Sendable, Equatable {
    public let tool: String
    /// May contain `{unusedHours}`, replaced with the conservative threshold.
    public let arguments: [String]

    public init(_ tool: String, _ arguments: String...) {
        self.tool = tool
        self.arguments = arguments
    }
}

/// A deletion VolumeCleaner performs itself. Paths may start with `~`.
///
/// `except` names entries directly inside the folder that are never removed
/// nor counted as freeable, e.g. a store other folders link into.
public enum FileOperation: Sendable, Equatable {
    /// Delete everything inside a folder, keeping the folder.
    case removeContents(String, except: Set<String> = [])
    /// Delete what has not been used since the conservative threshold.
    /// `except` names entries at the level the unit judges.
    case removeUnused(String, UnusedUnit, except: Set<String> = [])
    /// Delete every entry `depth` levels below the folder, except those named
    /// in `except` at that level, e.g. every conversation in each project
    /// folder but the project's memory.
    case removeItems(String, depth: Int, except: Set<String> = [])
    /// Delete everything inside a project's dependency or build folder, such
    /// as `node_modules`, keeping the folder. Checked again when it runs: the
    /// folder must still be a real folder (not a symbolic link) whose project
    /// files next to it still make it rebuildable; otherwise it is skipped.
    case removeRebuildable(String)

    public var path: String {
        switch self {
        case .removeContents(let path, _), .removeUnused(let path, _, _), .removeItems(let path, _, _),
             .removeRebuildable(let path): path
        }
    }

    /// Entries directly inside `path` that are kept.
    public var kept: Set<String> {
        switch self {
        case .removeContents(_, let kept), .removeUnused(_, _, let kept), .removeItems(_, _, let kept): kept
        case .removeRebuildable: []
        }
    }
}

public enum CleanupStep: Sendable {
    /// Run the tool's own command. If the tool is not installed or the command
    /// fails, do `otherwise` instead; with nothing to fall back to, a missing
    /// tool skips the step and a failing command is reported.
    case run(ToolCommand, otherwise: [FileOperation] = [])
    case files(FileOperation)
}

/// Everything needed to clean one location in one mode.
public struct CleanupPlan: Sendable {
    public let steps: [CleanupStep]
    /// One sentence telling the user what will be removed.
    public let effect: String
    /// Asks the tool how much it would free. When absent (or it returns `nil`)
    /// the estimate is measured from the plan's file operations instead.
    public let estimate: (@Sendable (CleanupContext) async -> Int64?)?

    public init(
        _ steps: [CleanupStep],
        effect: String,
        estimate: (@Sendable (CleanupContext) async -> Int64?)? = nil
    ) {
        self.steps = steps
        self.effect = effect
        self.estimate = estimate
    }
}

/// A well-known location that tends to grow and is safe to clean, such as a
/// package manager cache.
public struct CleanupTarget: Sendable, Identifiable {
    public let id: String
    public let name: String
    public let category: CleanupCategory
    /// The ecosystem whose tools fill the location, if it belongs to one.
    public let ecosystem: Ecosystem?
    /// What lives there and what cleaning it costs the user.
    public let summary: String
    /// Executable that owns the location, when there is one.
    public let tool: String?
    /// Where it lives (may start with `~`). Their combined size is the total
    /// shown for the target, and these are the folders marked in the tree.
    public let paths: [String]
    public let full: CleanupPlan
    /// `nil` when nothing short of a full clean is safe.
    public let conservative: CleanupPlan?

    public init(
        id: String, name: String, category: CleanupCategory, ecosystem: Ecosystem? = nil, summary: String,
        tool: String? = nil, paths: [String], full: CleanupPlan, conservative: CleanupPlan?
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.ecosystem = ecosystem
        self.summary = summary
        self.tool = tool
        self.paths = paths
        self.full = full
        self.conservative = conservative
    }

    public func plan(for mode: CleanupMode) -> CleanupPlan? {
        switch mode {
        case .full: full
        case .conservative: conservative
        }
    }
}
