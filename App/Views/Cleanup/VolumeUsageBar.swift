import SwiftUI
import VolumeCleanerCore

/// A volume as one bar split into coloured parts, with a legend. Pointing at a
/// part or its legend entry fades the others.
struct VolumeUsageBar: View {
    let volume: Volume
    let usage: VolumeUsage
    @State private var highlighted: VolumeUsage.Kind?

    private static let spacing = 1.0

    private var segments: [VolumeUsage.Segment] {
        usage.segments.filter { $0.bytes > 0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(volume.name)
                Spacer()
                Text("\(volume.availableCapacity.formatted(.byteCount(style: .file))) free of \(volume.totalCapacity.formatted(.byteCount(style: .file)))")
                    .foregroundStyle(.secondary)
            }
            bar
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), alignment: .topLeading)], alignment: .leading, spacing: 8) {
                ForEach(segments) { segment in
                    VolumeUsageLegendItem(segment: segment)
                        .opacity(opacity(of: segment))
                        .onHover { highlight(segment, $0) }
                }
            }
        }
        .animation(.easeOut(duration: 0.15), value: highlighted)
    }

    private var bar: some View {
        GeometryReader { geometry in
            let width = geometry.size.width - Self.spacing * Double(max(0, segments.count - 1))
            HStack(spacing: Self.spacing) {
                ForEach(segments) { segment in
                    Rectangle()
                        .fill(segment.kind.color)
                        .frame(width: max(0, width * usage.share(of: segment)))
                        .contentShape(.rect)
                        .opacity(opacity(of: segment))
                        .onHover { highlight(segment, $0) }
                        .help(Text(verbatim: "\(segment.kind.title): \(segment.bytes.formatted(.byteCount(style: .file)))"))
                }
            }
        }
        .frame(height: Design.usageBarHeight)
        .background(.quaternary)
        .clipShape(.rect(cornerRadius: 6))
        // The legend says the same in words.
        .accessibilityHidden(true)
    }

    private func opacity(of segment: VolumeUsage.Segment) -> Double {
        highlighted == nil || highlighted == segment.kind ? 1 : 0.25
    }

    private func highlight(_ segment: VolumeUsage.Segment, _ isInside: Bool) {
        if isInside {
            highlighted = segment.kind
        } else if highlighted == segment.kind {
            highlighted = nil
        }
    }
}
