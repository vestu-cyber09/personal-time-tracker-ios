import SwiftUI
import WidgetKit

private struct TimerHomeWidgetEntry: TimelineEntry {
    let date: Date
}

private struct TimerHomeWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TimerHomeWidgetEntry {
        TimerHomeWidgetEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerHomeWidgetEntry) -> Void) {
        completion(TimerHomeWidgetEntry(date: Date()))
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<TimerHomeWidgetEntry>) -> Void
    ) {
        completion(Timeline(entries: [TimerHomeWidgetEntry(date: Date())], policy: .never))
    }
}

struct TimerHomeWidget: Widget {
    private let kind = "TimerHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TimerHomeWidgetProvider()) { _ in
            TimerHomeWidgetView()
        }
        .configurationDisplayName("Timer")
        .supportedFamilies([.systemSmall])
    }
}

private struct TimerHomeWidgetView: View {
    private let backgroundColor = Color(red: 0.035, green: 0.035, blue: 0.04)

    var body: some View {
        widgetContainer(
            VStack(alignment: .leading, spacing: 6) {
                Text("Timer")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                ForEach(SessionTimerMode.allCases) { mode in
                    TimerHomeWidgetRow(mode: mode)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        )
    }

    @ViewBuilder
    private func widgetContainer<Content: View>(_ content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) {
                backgroundColor
            }
        } else {
            content.background(backgroundColor)
        }
    }
}

private struct TimerHomeWidgetRow: View {
    let mode: SessionTimerMode

    private var title: String {
        mode == .stopwatch ? "Stopwatch" : "Timer"
    }

    private var symbolName: String {
        mode == .stopwatch ? "stopwatch" : "hourglass"
    }

    private let iconColor = Color(red: 34.0 / 255.0, green: 197.0 / 255.0, blue: 94.0 / 255.0)
    private let rowColor = Color(red: 0.11, green: 0.11, blue: 0.12)

    var body: some View {
        Link(destination: TimerWidgetRoute.url(for: mode)) {
            HStack(spacing: 5) {
                Image(systemName: symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 17)

                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 1, height: 18)

                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.5))
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
            .background(rowColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
