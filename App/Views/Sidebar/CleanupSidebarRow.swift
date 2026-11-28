import SwiftUI

struct CleanupSidebarRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let reclaimable = model.cleanup.reclaimable(.full)
        Label("Caches & Tools", systemImage: "sparkles")
            .badge(reclaimable > 0 ? Text(reclaimable, format: .byteCount(style: .file)) : nil)
    }
}
