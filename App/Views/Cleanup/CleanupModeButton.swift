import SwiftUI
import VolumeCleanerCore

/// Starts a cleanup in one mode and shows what it would free.
struct CleanupModeButton: View {
    let target: CleanupTarget
    let mode: CleanupMode
    let estimate: CleanupEstimate
    @Binding var request: CleanupRequest?

    private var isEnabled: Bool {
        switch estimate {
        case .unavailable: false
        case .unknown: true
        case .bytes(let bytes): bytes > 0
        }
    }

    /// Says in words what the unknown size icon stands for.
    private var help: String {
        let effect = target.plan(for: mode)?.effect ?? String(localized: "Only a full clean is safe for this location.")
        return estimate == .unknown ? "\(effect)\n\n\(String(localized: "Size unknown"))" : effect
    }

    var body: some View {
        Button(action: ask) {
            VStack(spacing: 1) {
                Text(mode.title)
                    .font(.callout)
                switch estimate {
                case .unavailable:
                    Text("Not available")
                case .unknown:
                    Label("Size unknown", systemImage: "questionmark.circle")
                        .labelStyle(.iconOnly)
                case .bytes(let bytes):
                    Text(bytes, format: .byteCount(style: .file))
                        .monospacedDigit()
                        .bold()
                }
            }
            .frame(minWidth: 96)
            .padding(.vertical, 2)
        }
        .buttonStyle(.bordered)
        .tint(mode == .full ? .orange : nil)
        .disabled(!isEnabled)
        .help(help)
        .accessibilityInputLabels([Text(verbatim: "\(mode.title) \(target.name)")])
    }

    private func ask() {
        request = CleanupRequest(target: target, mode: mode)
    }
}
