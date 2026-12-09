import SwiftUI

/// "Check for Updates…", for the app menu and Settings; hidden when the build
/// doesn't update itself.
struct CheckForUpdatesButton: View {
    let updater: AppUpdater

    var body: some View {
        if updater.isAvailable {
            Button("Check for Updates…", action: check)
                .disabled(!updater.canCheckForUpdates)
        }
    }

    private func check() {
        updater.checkForUpdates()
    }
}
