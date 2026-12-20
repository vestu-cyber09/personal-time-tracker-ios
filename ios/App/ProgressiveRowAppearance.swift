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

private struct ProgressiveRowAppearance: ViewModifier {
    let index: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 6)
            .task(id: index) {
                guard !isVisible else { return }
                let staggerFrames = min(max(index, 0), 24)
                if !reduceMotion && staggerFrames > 0 {
                    do {
                        try await Task.sleep(
                            nanoseconds: UInt64(staggerFrames) * 16_666_667
                        )
                    } catch {
                        return
                    }
                }
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
                    isVisible = true
                }
            }
    }
}

extension View {
    func progressiveRowAppearance(index: Int) -> some View {
        modifier(ProgressiveRowAppearance(index: index))
    }
}
