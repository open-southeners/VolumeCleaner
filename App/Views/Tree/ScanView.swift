import SwiftUI

/// Everything about one volume or folder: start, progress, and the size tree.
struct ScanView: View {
    @Environment(AppModel.self) private var model
    let session: ScanSession

    /// Whether missing Full Disk Access affects this location.
    private var needsFullDiskAccess: Bool {
        guard !model.hasFullDiskAccess else { return false }
        let home = NSHomeDirectory()
        return session.rootPath == "/" || home.hasPrefix(session.rootPath + "/") || session.rootPath.hasPrefix(home)
    }

    var body: some View {
        VStack(spacing: 0) {
            if needsFullDiskAccess {
                FullDiskAccessBanner()
            }
            switch session.phase {
            case .idle:
                ScanStartView(session: session)
            case .failed(let message):
                ContentUnavailableView {
                    Label("Scan Failed", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again", action: session.startScan)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .scanning where session.root == nil:
                ScanProgressView(session: session)
            case .scanning, .finished:
                if !session.ecosystemTotals.isEmpty {
                    EcosystemFilterBar(session: session)
                    Divider()
                }
                if session.phase == .finished, !session.tips.isEmpty {
                    TipsStrip(session: session)
                    Divider()
                }
                TreeTable(session: session)
            }
        }
        .navigationTitle(session.title)
        .navigationSubtitle(session.rootPath)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if session.isScanning {
                    Button("Stop", systemImage: "stop.fill", action: session.cancelScan)
                } else {
                    Button(action: session.startScan) {
                        if session.root == nil {
                            Label("Scan", systemImage: "arrow.clockwise")
                        } else {
                            Label("Rescan", systemImage: "arrow.clockwise")
                        }
                    }
                }
            }
        }
    }
}
