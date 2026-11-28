import ArgumentParser
import VolumeCleanerCore

struct Targets: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List known caches with their size and what each cleanup mode would free."
    )

    @Option(help: "Days without use before something counts as long unused.")
    var days = 30

    @Flag(help: "Also list locations that do not exist on this machine.")
    var all = false

    func run() async {
        let engine = CleanupEngine(context: CleanupContext(unusedDays: days))
        let statuses = await withTaskGroup(of: (String, TargetStatus).self) { group in
            for target in CleanupCatalog.all {
                group.addTask { (target.id, await engine.status(of: target)) }
            }
            return await group.reduce(into: [String: TargetStatus]()) { $0[$1.0] = $1.1 }
        }

        print("ID".padded(to: 22), "TOTAL".leftPadded(to: 11), "CONSERVATIVE".leftPadded(to: 13), "FULL".leftPadded(to: 11), " NAME")
        var conservativeSum: Int64 = 0
        var fullSum: Int64 = 0
        for category in CleanupCategory.allCases {
            for target in CleanupCatalog.all where target.category == category {
                guard let status = statuses[target.id], status.isPresent || all else { continue }
                conservativeSum += status.conservative.bytes ?? 0
                fullSum += status.full.bytes ?? 0
                print(
                    target.id.padded(to: 22),
                    status.totalSize.byteCount.leftPadded(to: 11),
                    text(status.conservative).leftPadded(to: 13),
                    text(status.full).leftPadded(to: 11),
                    "", target.name + (status.isPresent ? "" : " (not found)")
                )
            }
        }
        print("\nReclaimable: \(conservativeSum.byteCount) conservative, \(fullSum.byteCount) full (unused = \(days) days; ? = known only after running)")
    }

    private func text(_ estimate: CleanupEstimate) -> String {
        switch estimate {
        case .unavailable: "-"
        case .unknown: "?"
        case .bytes(let bytes): bytes.byteCount
        }
    }
}
