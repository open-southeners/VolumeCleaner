import SwiftUI
import VolumeCleanerCore

/// One project of a project-dependencies cleanup: its name and place, the
/// folders that go and when its own files last changed.
struct ProjectCleanupListRow: View {
    let candidate: ProjectCleanupCandidate

    private var displayPath: String {
        let path = candidate.project.path
        let home = NSHomeDirectory()
        return path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    private var lastChange: Date? {
        let seconds = candidate.project.sourcesModified
        return seconds > 0 ? Date(timeIntervalSince1970: TimeInterval(seconds)) : nil
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(candidate.project.name)
                    .bold()
                Text(displayPath)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(candidate.project.path)
                Text(candidate.folders.map(\.name).joined(separator: ", "))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(candidate.size, format: .byteCount(style: .file))
                    .monospacedDigit()
                if let lastChange {
                    Text("Changed \(lastChange, format: .dateTime.year().month().day())")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}
