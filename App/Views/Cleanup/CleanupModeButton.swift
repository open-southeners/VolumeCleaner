import SwiftUI
import VolumeCleanerCore

/// Starts a cleanup in one mode and shows what it would free.
struct CleanupModeButton: View {
    let target: CleanupTarget
    let mode: CleanupMode
    let estimate: CleanupEstimate
    @Binding var request: CleanupRequest?

    private var title: String {
        mode == .full ? "Full" : "Conservative"
    }

    private var isEnabled: Bool {
        switch estimate {
        case .unavailable: false
        case .unknown: true
        case .bytes(let bytes): bytes > 0
        }
    }

    var body: some View {
        Button(action: ask) {
            VStack(spacing: 1) {
                Text(title)
                    .font(.callout)
                switch estimate {
                case .unavailable:
                    Text("Not available")
                case .unknown:
                    Text("Size unknown")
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
        .help(target.plan(for: mode)?.effect ?? "Only a full clean is safe for this location.")
        .accessibilityInputLabels(["\(title) clean \(target.name)"])
    }

    private func ask() {
        request = CleanupRequest(target: target, mode: mode)
    }
}
