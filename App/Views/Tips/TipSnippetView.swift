import SwiftUI
import VolumeCleanerCore

/// A command or settings to copy, with where they go.
struct TipSnippetView: View {
    let snippet: TipSnippet
    @State private var isCopied = false
    @State private var resetTask: Task<Void, Never>?

    private var place: String {
        switch snippet {
        case .command: "In Terminal"
        case .config(let file, _): "In \(file)"
        }
    }

    private var copyLabel: String {
        switch snippet {
        case .command: "Copy command"
        case .config: "Copy settings"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(place)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "doc.on.doc", action: copy)
                    .controlSize(.small)
                    .help(copyLabel)
                    .accessibilityLabel(isCopied ? "Copied" : copyLabel)
            }
            Text(snippet.text)
                .font(.callout.monospaced())
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 6))
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(snippet.text, forType: .string)
        isCopied = true
        resetTask?.cancel()
        resetTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}
