import SwiftUI

/// One ecosystem in the filter bar: its colour, name and size. Clicking it
/// filters the tree by it, or clears the filter when it is the active one.
struct EcosystemChip: View {
    let total: EcosystemTotal
    let session: ScanSession

    private var isActive: Bool { session.ecosystemFilter == total.ecosystem }

    var body: some View {
        let ecosystem = total.ecosystem
        Button(action: toggle) {
            HStack(spacing: 5) {
                Image(systemName: ecosystem.symbolName ?? "circle.fill")
                    .imageScale(.small)
                    .foregroundStyle(ecosystem.color)
                Text(ecosystem.name)
                Text(total.size, format: .byteCount(style: .file))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(ecosystem.color.opacity(isActive ? 0.3 : 0.1), in: .capsule)
            .overlay(ecosystem.color.opacity(isActive ? 0.9 : 0.3), in: .capsule.stroke(lineWidth: isActive ? 1.5 : 0.5))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(isActive ? Text("Show all folders") : Text("Show only where \(ecosystem.name) takes space"))
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func toggle() {
        session.toggleFilter(total.ecosystem)
    }
}
