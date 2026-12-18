import SwiftUI

@main
struct VolumeCleanerApp: App {
    @State private var model = AppModel()
    @State private var updater = AppUpdater()

    var body: some Scene {
        Window(Text(verbatim: "VolumeCleaner"), id: "main") {
            ContentView()
                .environment(model)
        }
        .defaultSize(width: 1120, height: 720)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesButton(updater: updater)
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .environment(updater)
        }
    }
}
