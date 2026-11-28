import SwiftUI

struct FullDiskAccessBanner: View {
    var body: some View {
        HStack {
            Label {
                Text("Without Full Disk Access, macOS asks before protected folders are read, and Mail, Messages and the Trash can't be measured.")
            } icon: {
                Image(systemName: "lock.shield")
                    .foregroundStyle(.orange)
            }
            Spacer()
            Button("Open Privacy Settings…", action: FullDiskAccess.openSettings)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.orange.opacity(0.12))
    }
}
