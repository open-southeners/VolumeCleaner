import VolumeCleanerCore

/// Space one ecosystem takes in a scanned tree: its rebuildable folders plus
/// its known cache locations.
struct EcosystemTotal: Identifiable, Equatable {
    let ecosystem: Ecosystem
    let size: Int64

    var id: Ecosystem { ecosystem }
}
