import SwiftUI
import VolumeCleanerCore

/// How each part of a volume looks in the usage bar and its legend.
extension VolumeUsage.Kind {
    var title: String {
        switch self {
        case .category(let category): category.title
        case .other: String(localized: "Other data")
        case .free: String(localized: "Free")
        }
    }

    /// Fixed system colours, so they adapt to light and dark mode.
    var color: Color {
        switch self {
        case .category(.projects): .green
        case .category(.packageManagers): .orange
        case .category(.buildTools): .cyan
        case .category(.containers): .brown
        case .category(.xcode): .pink
        case .category(.browsers): .indigo
        case .category(.aiAgents): .purple
        case .category(.webBrowsers): .yellow
        case .category(.system): .blue
        case .other: .gray
        case .free: .clear
        }
    }
}
