import SwiftUI
import VolumeCleanerCore

/// One dot per ecosystem of a project folder, naming its package managers on hover.
struct ProjectDots: View {
    let managers: PackageManagerSet

    private static let maximum = 4

    var body: some View {
        let names = managers.members.map(\.name).joined(separator: ", ")
        HStack(spacing: 3) {
            ForEach(managers.ecosystems.prefix(Self.maximum), id: \.self) { ecosystem in
                Circle()
                    .fill(ecosystem.color)
                    .frame(width: 7, height: 7)
            }
        }
        .fixedSize()
        .help(names)
        .accessibilityElement()
        .accessibilityLabel("Project: \(names)")
    }
}
