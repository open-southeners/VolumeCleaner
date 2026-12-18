import SwiftUI

struct TipsSidebarRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let count = model.tipCount
        Label("Tips", systemImage: "lightbulb")
            .badge(count)
            .accessibilityValue(Text("\(count) tips"))
    }
}
