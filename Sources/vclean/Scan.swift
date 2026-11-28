import ArgumentParser
import Foundation
import VolumeCleanerCore

struct Scan: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the heaviest folders and files under a path.")

    @Argument(help: "Folder or volume to scan.")
    var path = "."

    @Option(name: .shortAndLong, help: "How many levels to print.")
    var depth = 2

    @Option(name: .shortAndLong, help: "How many entries to print per folder.")
    var top = 10

    func run() async throws {
        let options = ScanOptions.forVolume(at: path)
        let progress = ScanProgress()
        let start = ContinuousClock.now
        let root = try await DiskScanner(options: options).scan(path, progress: progress)
        let elapsed = ContinuousClock.now - start

        printNode(root, indent: 0, parentSize: root.size)
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        FileHandle.standardError.write(Data(
            "\n\(root.fileCount.formatted()) files, \(root.size.byteCount), scanned in \(seconds.formatted(.number.precision(.fractionLength(1)))) s\n".utf8
        ))
    }

    private func printNode(_ node: FileNode, indent: Int, parentSize: Int64) {
        let share = parentSize > 0 ? Double(node.size) / Double(parentSize) : 0
        let marker = node.isDirectory ? "/" : ""
        var notes: [String] = []
        if node.flags.contains(.unreadable) { notes.append("no access") }
        if node.flags.contains(.mountPoint) { notes.append("other volume") }
        if node.flags.contains(.excluded) { notes.append("skipped") }
        if node.flags.contains(.dataless) { notes.append("in the cloud") }
        let note = notes.isEmpty ? "" : "  [\(notes.joined(separator: ", "))]"
        let name = indent == 0 ? node.name : node.name + marker
        print(
            node.size.byteCount.leftPadded(to: 10),
            share.formatted(.percent.precision(.fractionLength(0))).leftPadded(to: 5),
            String(repeating: "  ", count: indent) + name + note
        )
        guard indent < depth else { return }
        for child in node.children.prefix(top) {
            printNode(child, indent: indent + 1, parentSize: node.size)
        }
        let hidden = node.children.count - min(top, node.children.count)
        let pad = String(repeating: " ", count: 17) + String(repeating: "  ", count: indent + 1)
        if hidden > 0 { print(pad + "… \(hidden) more") }
        if node.unlistedFileCount > 0 {
            print(pad + "(\(node.unlistedFileCount.formatted()) smaller files, \(node.unlistedFileSize.byteCount))")
        }
    }
}
