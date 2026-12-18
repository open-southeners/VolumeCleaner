import SwiftUI
import VolumeCleanerCore

/// A tip's symbol, title, kind, ecosystem and the size it is about, read by
/// VoiceOver as one line.
struct TipHeader: View {
    let tip: Tip

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: tip.ecosystem?.symbolName ?? "lightbulb")
                .font(.headline)
                .imageScale(.large)
                .foregroundStyle(tip.ecosystem?.color ?? Color.accentColor)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(tip.title)
                    .font(.headline)
                HStack(spacing: 8) {
                    TreeTag(text: tip.kind.name, color: tip.ecosystem?.color, help: tip.kind.explanation)
                    if let ecosystem = tip.ecosystem {
                        Text(ecosystem.name)
                    }
                    Text("\(tip.involvedSize.formatted(.byteCount(style: .file))) involved")
                        .monospacedDigit()
                        .help("Combined size of what this tip is about. Not what following it would free.")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
