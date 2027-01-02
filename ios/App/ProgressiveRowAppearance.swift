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

private struct ProgressiveRowAppearanceKey: Hashable {
    let file: String
    let line: Int
    let index: Int
}

final class ProgressiveRowAppearanceSession {
    private var appearedRows = Set<ProgressiveRowAppearanceKey>()

    func hasAppeared(file: String, line: Int, index: Int) -> Bool {
        appearedRows.contains(ProgressiveRowAppearanceKey(file: file, line: line, index: index))
    }

    func markAppeared(file: String, line: Int, index: Int) {
        appearedRows.insert(ProgressiveRowAppearanceKey(file: file, line: line, index: index))
    }

    func reset() {
        appearedRows.removeAll()
    }
}

private struct ProgressiveRowAppearanceSessionKey: EnvironmentKey {
    static let defaultValue: ProgressiveRowAppearanceSession? = nil
}

private struct ProgressiveRowAppearanceVisitKey: EnvironmentKey {
    static let defaultValue = 0
}

private struct ProgressiveRowAppearanceEnabledKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var progressiveRowAppearanceSession: ProgressiveRowAppearanceSession? {
        get { self[ProgressiveRowAppearanceSessionKey.self] }
        set { self[ProgressiveRowAppearanceSessionKey.self] = newValue }
    }

    var progressiveRowAppearanceVisit: Int {
        get { self[ProgressiveRowAppearanceVisitKey.self] }
        set { self[ProgressiveRowAppearanceVisitKey.self] = newValue }
    }

    var progressiveRowAppearanceEnabled: Bool {
        get { self[ProgressiveRowAppearanceEnabledKey.self] }
        set { self[ProgressiveRowAppearanceEnabledKey.self] = newValue }
    }
}

private struct ProgressiveRowAppearance: ViewModifier {
    let index: Int
    let file: String
    let line: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.progressiveRowAppearanceSession) private var session
    @Environment(\.progressiveRowAppearanceVisit) private var visit
    @Environment(\.progressiveRowAppearanceEnabled) private var isEnabled
    @State private var revealedVisit = -1
    @State private var revealedKey: ProgressiveRowAppearanceKey?

    private var appearanceKey: ProgressiveRowAppearanceKey {
        ProgressiveRowAppearanceKey(file: file, line: line, index: index)
    }

    private var hasAppearedThisVisit: Bool {
        session?.hasAppeared(file: file, line: line, index: index) == true ||
            (revealedVisit == visit && revealedKey == appearanceKey)
    }

    func body(content: Content) -> some View {
        content
            .opacity(hasAppearedThisVisit || !isEnabled ? 1 : 0)
            .offset(y: hasAppearedThisVisit || !isEnabled ? 0 : 6)
            .task(id: AppearanceTaskID(
                visit: visit,
                isEnabled: isEnabled,
                key: appearanceKey
            )) {
                guard isEnabled,
                      !hasAppearedThisVisit else {
                    if hasAppearedThisVisit {
                        revealedVisit = visit
                        revealedKey = appearanceKey
                    }
                    return
                }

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
                    revealedVisit = visit
                    revealedKey = appearanceKey
                }
                session?.markAppeared(file: file, line: line, index: index)
            }
    }

    private struct AppearanceTaskID: Hashable {
        let visit: Int
        let isEnabled: Bool
        let key: ProgressiveRowAppearanceKey
    }
}

extension View {
    func progressiveRowAppearance(
        index: Int,
        file: String = #fileID,
        line: Int = #line
    ) -> some View {
        modifier(ProgressiveRowAppearance(index: index, file: file, line: line))
    }
}

struct TrackerSectionHeader: View {
    let title: String
    var backgroundColor: Color = TrackerTheme.surface

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.secondary)
            .textCase(nil)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                backgroundColor.ignoresSafeArea(edges: .horizontal)
            }
            .listRowBackground(backgroundColor)
            .accessibilityAddTraits(.isHeader)
    }
}

struct HistoryPageLoadingFooter: View {
    let pageKey: Int
    let title: String
    let isLoading: Bool
    let error: String?
    var showsLoadingIndicator = true
    let loadMore: () async -> Void

    @State private var requestedPageKey: Int?

    var body: some View {
        VStack(spacing: 8) {
            if isLoading && showsLoadingIndicator {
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
