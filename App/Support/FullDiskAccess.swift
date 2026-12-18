import AppKit

/// macOS hides Mail, Messages, Safari data, other apps' containers and the
/// Trash from apps without Full Disk Access; a scan then under-reports them.
enum FullDiskAccess {
    /// There is no API to ask; reading a file only that permission unlocks is
    /// the accepted way to find out. The system TCC database is always there
    /// and readable by everyone except for that permission; the per-user one
    /// is missing on recent macOS, so it is only a fallback.
    static var isGranted: Bool {
        let probes = [
            "/Library/Application Support/com.apple.TCC/TCC.db",
            NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db",
        ]
        return probes.contains { path in
            let descriptor = open(path, O_RDONLY)
            guard descriptor >= 0 else { return false }
            close(descriptor)
            return true
        }
    }

    @MainActor
    static func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") else { return }
        NSWorkspace.shared.open(url)
    }
}
