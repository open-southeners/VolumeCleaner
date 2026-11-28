import SwiftUI

/// Totals of the scan and of the current selection.
struct ScanStatusBar: View {
    @Environment(AppModel.self) private var model
    let session: ScanSession

    /// Space the volume reports as used that the scan could not reach:
    /// snapshots, protected data, other hidden system volumes.
    private var unmeasured: Int64? {
        guard let volume = model.volume(at: session.rootPath), let root = session.root else { return nil }
        let difference = volume.usedCapacity - root.size
        return difference > 1_000_000_000 ? difference : nil
    }

    var body: some View {
        HStack(spacing: 12) {
            if session.isScanning {
                ProgressView()
                    .controlSize(.small)
                Text("Rescanning…")
            } else if let root = session.root {
                Text("\(root.size.formatted(.byteCount(style: .file))) in \(root.fileCount.formatted()) files")
                if let duration = session.duration {
                    Text("Scanned in \(duration.formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated)))")
                }
                if let unmeasured {
                    Text("\(unmeasured.formatted(.byteCount(style: .file))) not measured")
                        .help("Space the volume reports as used that a scan can't see: snapshots, protected or system data.")
                }
            }
            Spacer()
            if !session.selection.isEmpty {
                Text("\(session.selection.count) selected, \(session.selectedSize.formatted(.byteCount(style: .file)))")
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .monospacedDigit()
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(.bar)
    }
}
