import VolumeCleanerCore

/// The user's projects one finished scan found, for the "Project
/// dependencies" cleanup.
struct ProjectSource {
    /// The scanned location, as the sidebar names it.
    let title: String
    let projects: [DetectedProject]
}
