import SwiftUI

/// The tips of the given locations as cards, with a heading per location when
/// there is more than one.
struct TipList: View {
    @Environment(AppModel.self) private var model
    let sessions: [ScanSession]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(sessions, id: \.rootPath) { session in
                        if sessions.count > 1 {
                            Text(session.title)
                                .font(.title3.bold())
                                .help(session.rootPath)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.top, 4)
                        }
                        ForEach(session.tips) { tip in
                            TipCard(tip: tip, session: session)
                                .id(TipReference(rootPath: session.rootPath, tipID: tip.id))
                        }
                    }
                }
                .frame(maxWidth: 820, alignment: .leading)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .onAppear {
                scrollToHighlighted(proxy)
            }
            .onChange(of: model.highlightedTip) {
                scrollToHighlighted(proxy)
            }
        }
    }

    private func scrollToHighlighted(_ proxy: ScrollViewProxy) {
        guard let tip = model.highlightedTip else { return }
        Task {
            await Task.yield()
            proxy.scrollTo(tip, anchor: .top)
            model.highlightedTip = nil
        }
    }
}
