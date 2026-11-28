import VolumeCleanerCore

/// A cleanup the user asked for and has not confirmed yet.
struct CleanupRequest: Identifiable {
    let target: CleanupTarget
    let mode: CleanupMode

    var id: String { target.id + "." + mode.rawValue }
}
