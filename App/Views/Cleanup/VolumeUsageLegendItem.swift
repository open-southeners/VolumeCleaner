import SwiftUI
import VolumeCleanerCore

/// The colour, name and size of one part of a volume.
struct VolumeUsageLegendItem: View {
    let segment: VolumeUsage.Segment

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            RoundedRectangle(cornerRadius: 3)
                .fill(segment.kind.color)
                .strokeBorder(.secondary, lineWidth: segment.kind == .free ? 1 : 0)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(segment.kind.title)
                Text(segment.bytes, format: .byteCount(style: .file))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
