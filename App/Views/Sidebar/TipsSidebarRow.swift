import SwiftUI

struct TipsSidebarRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let count = model.tipCount
        Label("Tips", systemImage: "lightbulb")
            .badge(count)
            .accessibilityValue(count == 1 ? "1 tip" : "\(count) tips")
    }
}
