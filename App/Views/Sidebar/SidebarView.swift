import SwiftUI

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @State private var isChoosingFolder = false

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section("Volumes") {
                ForEach(model.volumes) { volume in
                    VolumeRow(volume: volume)
                        .tag(SidebarItem.location(volume.path))
                }
            }
            if !model.folders.isEmpty {
                Section("Folders") {
                    ForEach(model.folders, id: \.self) { folder in
                        FolderRow(path: folder)
                            .tag(SidebarItem.location(folder))
                    }
                }
            }
            Section("Cleanup") {
                CleanupSidebarRow()
                    .tag(SidebarItem.cleanup)
                TipsSidebarRow()
                    .tag(SidebarItem.tips)
            }
        }
        .toolbar {
            ToolbarItem {
                Button("Scan Folder…", systemImage: "folder.badge.plus", action: chooseFolder)
                    .help("Scan a single folder instead of a whole volume")
            }
        }
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder], onCompletion: folderChosen)
    }

    private func chooseFolder() {
        isChoosingFolder = true
    }

    private func folderChosen(_ result: Result<URL, any Error>) {
        if case .success(let url) = result {
            model.addFolder(url)
        }
    }
}
