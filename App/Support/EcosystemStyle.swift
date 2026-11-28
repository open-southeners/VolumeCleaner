import SwiftUI
import VolumeCleanerCore

/// How each ecosystem looks wherever it appears: tags, dots, chips. Fixed
/// system colours, so they adapt to light and dark mode and stay apart from
/// one another. The accent colour is left out so an ecosystem never looks
/// like an ordinary folder.
extension Ecosystem {
    var color: Color {
        switch self {
        case .node: .green
        case .php: .indigo
        case .rust: .orange
        case .go: .cyan
        case .python: .yellow
        case .jvm: .red
        case .apple: .pink
        case .containers: .brown
        }
    }

    /// An SF Symbol that fits, when one does.
    var symbolName: String? {
        switch self {
        case .node: "curlybraces"
        case .rust: "gearshape"
        case .jvm: "cup.and.saucer"
        case .apple: "apple.logo"
        case .containers: "shippingbox"
        case .php, .go, .python: nil
        }
    }
}
