import SwiftUI
import VolumeCleanerCore

/// The known locations with their size and what each cleanup mode would free.
struct CleanupView: View {
    @Environment(AppModel.self) private var model
    @State private var request: CleanupRequest?

    var body: some View {
        @Bindable var cleanup = model.cleanup
        List {
            Section {
                CleanupSummary(cleanup: cleanup)
            }
            ForEach(CleanupCategory.allCases, id: \.self) { category in
                let targets = cleanup.targets(in: category)
                if !targets.isEmpty {
                    Section(category.title) {
                        ForEach(targets) { target in
                            CleanupTargetRow(target: target, request: $request)
                        }
                    }
                }
            }
        }
        .listStyle(.inset)
        .navigationTitle("Caches & Tools")
        .navigationSubtitle(cleanup.isRefreshing ? Text("Measuring…") : Text(verbatim: ""))
        .toolbar {
            ToolbarItem {
                Toggle("Show Missing", systemImage: "eye", isOn: $cleanup.showsMissing)
                    .help("Also list tools and caches that are not on this Mac")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise", action: cleanup.refreshAll)
                    .disabled(cleanup.isRefreshing)
            }
        }
        .sheet(item: $request, content: CleanupConfirmationSheet.init)
        .task {
            if !cleanup.hasMeasuredCatalog {
                cleanup.refreshAll()
            }
        }
    }
}
