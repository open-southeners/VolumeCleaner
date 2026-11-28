import SwiftUI

/// A small capsule after a name, in the given colour or the accent colour.
/// The text stays in the primary colour so every hue reads in light and dark mode.
struct TreeTag: View {
    let text: String
    let color: Color?
    let help: String

    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(.tint.opacity(0.2), in: .capsule)
            .overlay(.tint.opacity(0.5), in: .capsule.stroke(lineWidth: 0.5))
            .tint(color)
            .fixedSize()
            .help(help)
    }
}
