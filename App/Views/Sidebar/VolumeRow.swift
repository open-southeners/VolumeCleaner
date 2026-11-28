import SwiftUI
import VolumeCleanerCore

struct VolumeRow: View {
    let volume: Volume

    private var usedFraction: Double {
        volume.totalCapacity > 0 ? Double(volume.usedCapacity) / Double(volume.totalCapacity) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(volume.name, systemImage: volume.isInternal ? "internaldrive" : "externaldrive")
            ProgressView(value: usedFraction)
                .tint(usedFraction > 0.9 ? .red : .accentColor)
                .accessibilityLabel("Used space")
            Text("\(volume.availableCapacity.formatted(.byteCount(style: .file))) free of \(volume.totalCapacity.formatted(.byteCount(style: .file)))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
