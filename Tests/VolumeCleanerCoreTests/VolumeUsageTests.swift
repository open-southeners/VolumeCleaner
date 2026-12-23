import Testing
@testable import VolumeCleanerCore

@Suite struct VolumeUsageTests {
    private func volume(_ path: String, total: Int64 = 1000, available: Int64 = 100) -> Volume {
        Volume(
            path: path, name: path, totalCapacity: total, availableCapacity: available,
            isInternal: true, isRemovable: false, isReadOnly: false
        )
    }

    @Test func splitsTheVolumeBiggestCategoryFirst() {
        let disk = volume("/")
        let usage = VolumeUsage(of: disk, mounted: [disk], sizes: [
            .xcode: ["/Users/me/a": 50],
            .packageManagers: ["/Users/me/b": 120, "/Users/me/c": 80],
            .system: ["/Users/me/d": 0],
        ])

        #expect(usage.segments.map(\.kind) == [.category(.packageManagers), .category(.xcode), .other, .free])
        #expect(usage.segments.map(\.bytes) == [200, 50, 650, 100])
        #expect(usage.share(of: usage.segments[0]) == 0.2)
    }

    @Test func leavesOutLocationsOnOtherVolumes() {
        let disk = volume("/")
        let backup = volume("/Volumes/Backup")
        let sizes: [CleanupCategory: [String: Int64]] = [
            .projects: ["/Users/me/app/node_modules": 30, "/Volumes/Backup/app/node_modules": 70, "/Volumes/Backup 2/x": 5],
        ]

        #expect(VolumeUsage(of: disk, mounted: [disk, backup], sizes: sizes).segments.first?.bytes == 35)
        #expect(VolumeUsage(of: backup, mounted: [disk, backup], sizes: sizes).segments.first?.bytes == 70)
    }

    @Test func fillsTheBarWhenLocationsAddUpToMoreThanIsUsed() {
        let disk = volume("/", total: 100, available: 50)
        let usage = VolumeUsage(of: disk, mounted: [disk], sizes: [.containers: ["/x": 150]])

        #expect(usage.segments.map(\.bytes) == [150, 0, 50])
        #expect(usage.segments.map(usage.share).reduce(0, +) == 1)
    }
}
