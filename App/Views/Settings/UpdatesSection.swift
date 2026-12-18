import SwiftUI

/// Sparkle's update settings; only in builds that update themselves.
struct UpdatesSection: View {
    @Environment(AppUpdater.self) private var updater

    var body: some View {
        @Bindable var updater = updater
        if updater.isAvailable {
            Section {
                Toggle("Check for updates automatically", isOn: $updater.automaticallyChecksForUpdates)
                LabeledContent {
                    CheckForUpdatesButton(updater: updater)
                } label: {
                    Text("Last checked")
                    if let date = updater.lastUpdateCheckDate {
                        Text(date, format: .dateTime.year().month(.abbreviated).day().hour().minute())
                    } else {
                        Text("Never")
                    }
                }
            } header: {
                Text("Updates")
            } footer: {
                Text("Updates are downloaded from the project's GitHub releases and verified before they are installed.")
            }
        }
    }
}
