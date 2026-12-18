import SwiftUI

/// Where the project entry's numbers come from: the projects of the scanned
/// locations, and only those.
struct ProjectSourcesNote: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let cleanup = model.cleanup
        let count = cleanup.projectCandidates.count
        let locations = cleanup.projectLocations.formatted(.list(type: .and))
        Text("\(count) projects in \(locations). Only projects in scanned locations are known; scan another volume or folder to include its projects.")
            .font(.callout)
            .foregroundStyle(.tertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
