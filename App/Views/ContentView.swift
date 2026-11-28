import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 250)
        } detail: {
            switch model.selection {
            case .location(let path):
                if let session = model.sessions[path] {
                    ScanView(session: session)
                        .id(path)
                } else {
                    ContentUnavailableView("Not Available", systemImage: "externaldrive.badge.xmark")
                }
            case .cleanup:
                CleanupView()
            case .tips:
                TipsView()
            case nil:
                ContentUnavailableView("Select a Volume", systemImage: "externaldrive")
            }
        }
        .task {
            await model.observeVolumeChanges()
        }
        .onChange(of: scenePhase) {
            // The user may have just granted access in System Settings.
            model.recheckFullDiskAccess()
        }
    }
}
