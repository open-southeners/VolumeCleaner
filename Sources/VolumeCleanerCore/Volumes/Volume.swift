import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

/// A mounted volume the user can scan.
public struct Volume: Sendable, Identifiable, Hashable {
    /// Mount point, e.g. `/` or `/Volumes/Backup`.
    public let path: String
    public let name: String
    public let totalCapacity: Int64
    /// Space available to the user, counting what the system can free on demand.
    public let availableCapacity: Int64
    public let isInternal: Bool
    public let isRemovable: Bool
    public let isReadOnly: Bool

    public var id: String { path }
    public var usedCapacity: Int64 { max(0, totalCapacity - availableCapacity) }
    public var isBootVolume: Bool { path == "/" }

    public init(
        path: String, name: String, totalCapacity: Int64, availableCapacity: Int64,
        isInternal: Bool, isRemovable: Bool, isReadOnly: Bool
    ) {
        self.path = path
        self.name = name
        self.totalCapacity = totalCapacity
        self.availableCapacity = availableCapacity
        self.isInternal = isInternal
        self.isRemovable = isRemovable
        self.isReadOnly = isReadOnly
    }

    /// Volumes shown to the user, boot volume first. Hidden system volumes
    /// (recovery, preboot, swap) are left out.
    public static func mounted() -> [Volume] {
        #if os(macOS)
        let keys: [URLResourceKey] = [
            .volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey, .volumeIsInternalKey, .volumeIsRemovableKey,
            .volumeIsEjectableKey, .volumeIsReadOnlyKey,
        ]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: .skipHiddenVolumes) ?? []
        let volumes = urls.compactMap { url -> Volume? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  let total = values.volumeTotalCapacity, total > 0
            else { return nil }
            // "Important usage" is what Finder reports; network and some
            // external volumes only provide the plain figure.
            let important = values.volumeAvailableCapacityForImportantUsage ?? 0
            let available = important > 0 ? important : Int64(values.volumeAvailableCapacity ?? 0)
            return Volume(
                path: url.path,
                name: values.volumeName ?? url.lastPathComponent,
                totalCapacity: Int64(total),
                availableCapacity: available,
                isInternal: values.volumeIsInternal ?? false,
                isRemovable: (values.volumeIsRemovable ?? false) || (values.volumeIsEjectable ?? false),
                isReadOnly: values.volumeIsReadOnly ?? false
            )
        }
        return volumes.sorted { lhs, rhs in
            lhs.isBootVolume != rhs.isBootVolume ? lhs.isBootVolume : lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        #else
        // Other platforms only report the root file system for now.
        var info = statvfs()
        guard statvfs("/", &info) == 0 else { return [] }
        let blockSize = Int64(info.f_frsize)
        return [
            Volume(
                path: "/", name: "/",
                totalCapacity: Int64(info.f_blocks) * blockSize,
                availableCapacity: Int64(info.f_bavail) * blockSize,
                isInternal: true, isRemovable: false, isReadOnly: false
            ),
        ]
        #endif
    }
}
