/// Trade-offs between how much of a scan is kept in memory and how much detail
/// the tree shows. Sizes are always exact; the options only decide what is
/// listed individually.
public struct ScanOptions: Sendable {
    /// Files smaller than this are summed into their folder instead of being
    /// listed one by one.
    public var minimumListedFileSize: Int64
    /// Folders smaller than this keep their total but not their contents.
    public var minimumDetailedDirectorySize: Int64
    /// Absolute paths that are not descended into.
    public var excludedPaths: Set<String>
    /// How many directory levels below the root are scanned in parallel.
    public var parallelDepth: Int

    public init(
        minimumListedFileSize: Int64 = 512 * 1024,
        minimumDetailedDirectorySize: Int64 = 1024 * 1024,
        excludedPaths: Set<String> = [],
        parallelDepth: Int = 4
    ) {
        self.minimumListedFileSize = minimumListedFileSize
        self.minimumDetailedDirectorySize = minimumDetailedDirectorySize
        self.excludedPaths = excludedPaths
        self.parallelDepth = parallelDepth
    }

    /// Keeps every file and folder; meant for small subtrees loaded on demand.
    public static let fullDetail = ScanOptions(
        minimumListedFileSize: 0, minimumDetailedDirectorySize: 0, parallelDepth: 0
    )

    /// Options suited to scanning a whole volume mounted at `path`.
    public static func forVolume(at path: String) -> ScanOptions {
        var options = ScanOptions()
        #if os(macOS)
        if path == "/" {
            // The boot disk shows the data volume twice: merged into `/` and
            // again at this path. Counting both would double every user file.
            options.excludedPaths = ["/System/Volumes/Data"]
        }
        #endif
        return options
    }
}
