import SwiftUI

struct ProgressiveRowItem<Item: Identifiable>: Identifiable {
    let index: Int
    let item: Item

    var id: Item.ID { item.id }

    static func indexed(_ items: [Item]) -> [Self] {
        items.enumerated().map { index, item in
            Self(index: index, item: item)
        }
    }
}

extension View {
    func progressiveRowAppearance(index _: Int) -> some View {
        self
    }
}

struct HistoryPageLoadingFooter: View {
    let pageKey: Int
    let title: String
    let isLoading: Bool
    let error: String?
    let loadMore: () async -> Void

    @State private var requestedPageKey: Int?

    var body: some View {
        VStack(spacing: 8) {
            if isLoading {
                ProgressView(title)
            } else if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                Button("Retry") {
                    Task { await loadMore() }
                }
                .font(.caption.weight(.semibold))
            } else {
                ProgressView(title)
                    .hidden()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .onAppear {
            guard requestedPageKey != pageKey else { return }
            requestedPageKey = pageKey
            Task { await loadMore() }
        }
    }
}
