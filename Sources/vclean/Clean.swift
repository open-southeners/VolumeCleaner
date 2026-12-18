import ArgumentParser
import VolumeCleanerCore

/// `--mode unused|full`. `conservative`, the old name of `unused`, is still
/// accepted so existing scripts keep working.
enum ModeOption: String, CaseIterable, ExpressibleByArgument {
    case unused, full

    init?(argument: String) {
        self.init(rawValue: argument == "conservative" ? "unused" : argument)
    }

    var mode: CleanupMode {
        switch self {
        case .unused: .conservative
        case .full: .full
        }
    }
}

struct Clean: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Clean one or more known caches.")

    @Argument(help: "Target IDs, as listed by `vclean targets`.")
    var ids: [String]

    @Option(name: .customLong("mode"), help: "unused (long-unused content only) or full.")
    var modeOption: ModeOption = .unused

    private var mode: CleanupMode { modeOption.mode }

    @Option(help: "Days without use before something counts as long unused.")
    var days = 30

    @Flag(help: "Print what would happen without deleting anything.")
    var dryRun = false

    @Flag(name: .shortAndLong, help: "Do not ask for confirmation.")
    var yes = false

    func run() async throws {
        let engine = CleanupEngine(context: CleanupContext(unusedDays: days))
        let targets = try ids.map { id in
            guard let target = CleanupCatalog.target(withID: id) else {
                throw ValidationError("Unknown target '\(id)'. Run `vclean targets --all` to see the list.")
            }
            return target
        }

        for target in targets {
            guard let plan = target.plan(for: mode) else {
                print("\(target.name): no \(modeOption.rawValue) cleanup available, skipped.")
                continue
            }
            print("\(target.name) (\(modeOption.rawValue)): \(plan.effect)")
            for line in engine.describe(plan) { print("  • \(line)") }

            if !dryRun, !yes {
                print("Proceed? [y/N] ", terminator: "")
                guard readLine()?.lowercased().hasPrefix("y") == true else {
                    print("Skipped.")
                    continue
                }
            }

            let report = await engine.clean(target, mode: mode, dryRun: dryRun)
            if dryRun {
                let estimate = await engine.status(of: target).estimate(for: mode)
                print("  Would free: \(estimate.bytes?.byteCount ?? "unknown until run")")
                continue
            }
            for step in report.steps where step.status != .done {
                let label = step.status == .failed ? "FAILED" : "skipped"
                print("  \(label): \(step.description)\(step.detail.isEmpty ? "" : "\n    " + step.detail.replacing("\n", with: "\n    "))")
            }
            print("  Freed \(report.freedBytes.byteCount)\(report.succeeded ? "" : " (with errors)")")
        }
    }
}
