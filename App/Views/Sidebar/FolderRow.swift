import SwiftUI

struct FolderRow: View {
    @Environment(AppModel.self) private var model
    let path: String

    var body: some View {
        Label((path as NSString).lastPathComponent, systemImage: "folder")
            .help(path)
            .contextMenu {
                Button("Remove from Sidebar", systemImage: "minus.circle", action: remove)
            }
    }

    private func remove() {
        model.removeFolder(path)
    }
}
