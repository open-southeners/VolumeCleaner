import SwiftUI

struct ScanProgressView: View {
    let session: ScanSession

    var body: some View {
        // The scanner counts on background threads; sample it a few times a second.
        TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
            let snapshot = session.progress.snapshot
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                Text("\(snapshot.bytes.formatted(.byteCount(style: .file))) in \(snapshot.entries.formatted()) items")
                    .font(.title3)
                    .monospacedDigit()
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
