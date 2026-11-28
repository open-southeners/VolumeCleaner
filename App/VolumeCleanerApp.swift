import SwiftUI

@main
struct VolumeCleanerApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("VolumeCleaner", id: "main") {
            ContentView()
                .environment(model)
        }
        .defaultSize(width: 1120, height: 720)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}
