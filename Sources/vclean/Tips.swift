import ArgumentParser
import Foundation
import VolumeCleanerCore

struct Tips: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Suggest settings and tools that would change how much space your projects and tools take."
    )

    @Argument(help: "Folder to scan. Tips about folders in your home need a scan that contains them.")
    var path = "."

    @Option(help: "Days without changes before a project counts as dormant.")
    var days = 180

    @Flag(help: "Leave out tips that suggest switching to another tool.")
    var noAlternatives = false

    @Option(help: "How many evidence paths to print per tip.")
    var evidence = 5

    func run() async throws {
        let root = try await DiskScanner(options: ScanOptions.forVolume(at: path)).scan(path)
        let input = TipInput(root: root, rootPath: root.name, environment: TipEnvironment(dormantDays: days))
        var kinds = Set(TipKind.allCases)
        if noAlternatives { kinds.remove(.alternative) }
        let tips = TipEngine.tips(for: input, kinds: kinds)

        guard !tips.isEmpty else {
            print("No tips for \(root.name).")
            return
        }
        for (number, tip) in tips.enumerated() {
            if number > 0 { print() }
            let ecosystem = tip.ecosystem.map { ", \($0.name)" } ?? ""
            print("\(tip.title)  [\(tip.kind.name)\(ecosystem), \(tip.involvedSize.byteCount) involved]")
            print(wrapped(tip.detail, indent: "  "))
            switch tip.snippet {
            case .command(let command):
                print("\n  Run:")
                print("    " + command)
            case .config(let file, let text):
                print("\n  In \(file):")
                print(text.split(separator: "\n", omittingEmptySubsequences: false).map { "    " + $0 }.joined(separator: "\n"))
            case nil:
                break
            }
            if !tip.caveats.isEmpty {
                print("\n  Good to know:")
                for caveat in tip.caveats { print(wrapped(caveat, indent: "    ", first: "  • ")) }
            }
            print("\n  Found:")
            for item in tip.evidence.prefix(evidence) {
                print(item.size.byteCount.leftPadded(to: 12), item.path)
            }
            let hidden = tip.evidence.count - min(evidence, tip.evidence.count)
            if hidden > 0 { print(String(repeating: " ", count: 13) + "… \(hidden) more") }
            if let url = tip.learnMore { print("\n  More: \(url)") }
        }
    }

    /// Wraps text at 100 columns. `first` replaces the indent of the first line.
    private func wrapped(_ text: String, indent: String, first: String? = nil) -> String {
        var lines: [String] = []
        var line = first ?? indent
        var lineIsEmpty = true
        for word in text.split(separator: " ") {
            if !lineIsEmpty, line.count + 1 + word.count > 100 {
                lines.append(line)
                line = indent
                lineIsEmpty = true
            }
            line += (lineIsEmpty ? "" : " ") + word
            lineIsEmpty = false
        }
        lines.append(line)
        return lines.joined(separator: "\n")
    }
}
