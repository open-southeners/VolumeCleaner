import SwiftUI

struct ScanStartView: View {
    @Environment(AppModel.self) private var model
    let session: ScanSession

    var body: some View {
        ContentUnavailableView {
            Label(session.title, systemImage: model.volume(at: session.rootPath) == nil ? "folder" : "internaldrive")
        } description: {
            if let volume = model.volume(at: session.rootPath) {
                Text("\(volume.usedCapacity.formatted(.byteCount(style: .file))) used. Scan to see which folders take the space.")
            } else {
                Text("Scan to see which folders take the space.")
            }
        } actions: {
            Button("Scan", action: session.startScan)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
