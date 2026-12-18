import SwiftUI

struct ScanProgressView: View {
    let session: ScanSession

    var body: some View {
        // The scanner counts on background threads; sample it a few times a second.
        TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
            let snapshot = session.progress.snapshot
            VStack(spacing: 12) {
                if let expected = session.expectedBytes, expected > 0 {
                    // Clones, hard links and purgeable space make the counted
                    // bytes differ from the volume's used space, so stop short
                    // of 100% until the scan really ends.
                    let fraction = min(Double(snapshot.bytes) / Double(expected), 0.99)
                    ProgressView(value: fraction)
                        .frame(maxWidth: 320)
                    Text(fraction, format: .percent.precision(.fractionLength(0)))
                        .font(.title3)
                        .monospacedDigit()
                } else {
                    ProgressView()
                        .controlSize(.large)
                    Text("\(snapshot.entries) items")
                        .font(.title3)
                        .monospacedDigit()
                }
                Text(snapshot.currentPath)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("Waiting for macOS. If it is asking for permission to open a folder, answer to continue.")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .opacity(timeline.date.timeIntervalSince(snapshot.lastActivity) > 4 ? 1 : 0)
                Button("Stop", action: session.cancelScan)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
