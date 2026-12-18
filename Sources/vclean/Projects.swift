import ArgumentParser
import Foundation
import VolumeCleanerCore

struct Projects: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List projects under a path with their package managers and rebuildable folders, or empty those folders.",
        discussion: """
        With --clean, empties the dependency and build folders (node_modules, vendor, target…) of the projects \
        found, leaving folders git tracks alone. Unused only takes projects whose files have not changed \
        for --days; full takes every project.
        """
    )

    @Argument(help: "Folder to scan.")
    var path = "."

    @Option(name: .shortAndLong, help: "How many projects to print.")
    var top = 20

    @Flag(help: "Empty the dependency and build folders of the projects found.")
    var clean = false

    @Option(name: .customLong("mode"), help: "With --clean: unused (projects unchanged for --days) or full.")
    var modeOption: ModeOption = .unused

    private var mode: CleanupMode { modeOption.mode }

    @Option(help: "With --clean: days without changes before a project counts as unused.")
    var days = 30

    @Flag(help: "With --clean: print what would happen without deleting anything.")
    var dryRun = false

    @Flag(name: .shortAndLong, help: "With --clean: do not ask for confirmation.")
    var yes = false

    func validate() throws {
        if !clean, dryRun || yes {
            throw ValidationError("--dry-run and --yes only apply together with --clean.")
        }
    }

    func run() async throws {
        let root = try await DiskScanner(options: ScanOptions.forVolume(at: path)).scan(path)
        let index = ProjectIndex(root: root, rootPath: root.name)
        if clean {
            await cleanDependencies(of: index, rootPath: root.name)
        } else {
            list(index)
        }
    }

    private func list(_ index: ProjectIndex) {
        print("REBUILDABLE".leftPadded(to: 11), "TOTAL".leftPadded(to: 10), " SOURCES   ", "MANAGERS".padded(to: 24), "PATH")
        for project in index.projects.prefix(top) {
            print(
                project.rebuildableSize.byteCount.leftPadded(to: 11),
                project.size.byteCount.leftPadded(to: 10),
                "", date(project.sourcesModified),
                project.managers.map(\.name).joined(separator: ", ").padded(to: 24),
                project.path
            )
            for folder in project.rebuildable {
                print(folder.size.byteCount.leftPadded(to: 11), String(repeating: " ", count: 36), "  " + folder.name + "/")
            }
        }
        let hidden = index.projects.count - min(top, index.projects.count)
        if hidden > 0 { print("… \(hidden) more") }

        let legend = Ecosystem.allCases
            .compactMap { ecosystem in index.rebuildableSizeByEcosystem[ecosystem].map { "\(ecosystem.name) \($0.byteCount)" } }
            .joined(separator: ", ")
        print("\n\(Self.count(index.projects.count, "project")). Rebuildable: \(legend.isEmpty ? "none" : legend)")
    }

    private func cleanDependencies(of index: ProjectIndex, rootPath: String) async {
        let context = CleanupContext(unusedDays: days)
        let engine = CleanupEngine(context: context)
        let projects = UserProjects.select(from: index, rootPath: rootPath, home: context.home)
        let candidates = await ProjectDependencies.candidates(for: projects, context: context)
        guard let target = ProjectDependencies.target(for: candidates, context: context),
              let plan = target.plan(for: mode)
        else {
            print("No project has dependency or build folders to clean.")
            return
        }

        let selected = mode == .full ? candidates : candidates.filter { $0.isDormant(in: context) }
        print("\(target.name) (\(modeOption.rawValue)): \(plan.effect)")
        if selected.isEmpty { return }
        print("SIZE".leftPadded(to: 12), " CHANGED   ", "FOLDERS".padded(to: 24), "PROJECT")
        for candidate in selected.prefix(top) {
            print(
                candidate.size.byteCount.leftPadded(to: 12),
                "", date(candidate.project.sourcesModified),
                candidate.folders.map(\.name).joined(separator: ", ").padded(to: 24),
                abbreviated(candidate.project.path, home: context.home)
            )
        }
        let hidden = selected.count - min(top, selected.count)
        if hidden > 0 { print("… \(hidden) more (--top to list them)") }
        let folderCount = selected.reduce(0) { $0 + $1.folders.count }
        print("\(Self.count(folderCount, "folder")) in \(Self.count(selected.count, "project")), \(selected.reduce(0) { $0 + $1.size }.byteCount) when scanned.")

        if !dryRun, !yes {
            print("Proceed? [y/N] ", terminator: "")
            guard readLine()?.lowercased().hasPrefix("y") == true else {
                print("Skipped.")
                return
            }
        }

        if dryRun {
            let estimate = await engine.status(of: target).estimate(for: mode)
            print("Would free: \(estimate.bytes?.byteCount ?? "unknown until run")")
            return
        }
        let report = await engine.clean(target, mode: mode)
        // Hundreds of folders: summarise what did not go as planned.
        let skipped = Dictionary(grouping: report.steps.filter { $0.status == .skipped }, by: \.detail)
        for (reason, steps) in skipped.sorted(by: { $0.value.count > $1.value.count }) {
            print("skipped \(steps.count): \(reason)")
            for step in steps.prefix(5) { print("    \(step.description)") }
            if steps.count > 5 { print("    … and \(steps.count - 5) more") }
        }
        for step in report.steps where step.status == .failed {
            print("FAILED: \(step.description)\n    \(step.detail.replacing("\n", with: "\n    "))")
        }
        let done = report.steps.filter { $0.status == .done }.count
        print("Emptied \(done) folders. Freed \(report.freedBytes.byteCount)\(report.succeeded ? "" : " (with errors)")")
    }

    private func date(_ seconds: Int64) -> String {
        Date(timeIntervalSince1970: TimeInterval(seconds)).formatted(.iso8601.year().month().day())
    }

    private func abbreviated(_ path: String, home: String) -> String {
        path == home || path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    /// "1 project", "3 projects".
    private static func count(_ value: Int, _ noun: String) -> String {
        "\(value.formatted()) \(noun)\(value == 1 ? "" : "s")"
    }
}
