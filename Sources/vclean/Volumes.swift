import ArgumentParser
import VolumeCleanerCore

struct Volumes: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "List mounted volumes with their used and free space.")

    func run() {
        for volume in Volume.mounted() {
            let used = volume.usedCapacity.byteCount.leftPadded(to: 10)
            let total = volume.totalCapacity.byteCount
            let free = volume.availableCapacity.byteCount
            print("\(volume.name.padded(to: 24)) \(used) used of \(total), \(free) free   \(volume.path)")
        }
    }
}
