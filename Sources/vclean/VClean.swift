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

    static func main() async {
        useEnglish()
        await main(nil)
    }

    /// vclean is English only, but the core's text follows the Mac's preferred
    /// languages. Puts English first for this process alone (nothing is written
    /// to the user's defaults). Must run before any text is looked up: the
    /// language is chosen once, on the first lookup.
    private static func useEnglish() {
        #if canImport(Darwin)
        UserDefaults.standard.setVolatileDomain(["AppleLanguages": ["en"]], forName: UserDefaults.argumentDomain)
        #endif
    }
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
