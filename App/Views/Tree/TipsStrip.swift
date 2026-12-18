import SwiftUI

/// One line above the tree saying the scan has tips, with a way to them.
struct TipsStrip: View {
    @Environment(AppModel.self) private var model
    let session: ScanSession

    private var summary: String {
        let count = session.tips.count
        let involved = session.tips.reduce(Int64(0)) { $0 + $1.involvedSize }
        return String(localized: "\(count) tips · \(involved.formatted(.byteCount(style: .file))) involved")
    }

    var body: some View {
        HStack(spacing: 8) {
            Label(summary, systemImage: "lightbulb")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Show tips", action: showTips)
                .controlSize(.small)
        }
        .font(.callout)
        .padding(.horizontal)
        .padding(.vertical, 5)
        .background(.bar)
    }

    private func showTips() {
        model.showTips()
    }
}
