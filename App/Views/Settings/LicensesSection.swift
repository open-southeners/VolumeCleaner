import AppKit
import SwiftUI

/// Opens the bundled `ThirdPartyNotices.txt` (the licenses of the open-source
/// packages linked into the app) in the default text viewer.
struct LicensesSection: View {
    private let noticesURL = Bundle.main.url(forResource: "ThirdPartyNotices", withExtension: "txt")

    var body: some View {
        Section {
            Button("Third-party notices", action: openNotices)
                .disabled(noticesURL == nil)
        } header: {
            Text("About")
        } footer: {
            Text("VolumeCleaner is released under the MIT License and includes open-source software under its own license.")
        }
    }

    private func openNotices() {
        guard let noticesURL else { return }
        NSWorkspace.shared.open(noticesURL)
    }
}
