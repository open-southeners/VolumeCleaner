import SwiftUI

/// Every tip of every scanned location, one section per location.
struct TipsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let analysed = model.orderedSessions.filter { $0.projects != nil }
        let groups = analysed.filter { !$0.tips.isEmpty }
        Group {
            if analysed.isEmpty {
                ContentUnavailableView {
                    Label("Scan a volume or folder to get tips", systemImage: "lightbulb")
                } description: {
                    Text("Tips are based on what a scan finds: the projects, tools and caches in the scanned location.")
                }
            } else if groups.isEmpty {
                ContentUnavailableView {
                    Label("Nothing to suggest", systemImage: "lightbulb")
                } description: {
                    Text("The scanned locations show nothing a setting, another tool or a review would change.")
                }
            } else {
                TipList(sessions: groups)
            }
        }
        .navigationTitle("Tips")
    }
}
