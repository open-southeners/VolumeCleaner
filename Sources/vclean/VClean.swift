import ArgumentParser
import Foundation
import VolumeCleanerCore

@main
struct VClean: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "vclean",
        abstract: "See what fills your disks and clean well-known caches.",
        subcommands: [Volumes.self, Scan.self, Projects.self, Targets.self, Clean.self, Tips.self]
    )
}

extension Int64 {
    var byteCount: String {
        formatted(.byteCount(style: .file))
    }
}

extension String {
    func padded(to width: Int) -> String {
        count >= width ? self : self + String(repeating: " ", count: width - count)
    }

    func leftPadded(to width: Int) -> String {
        count >= width ? self : String(repeating: " ", count: width - count) + self
    }
}
