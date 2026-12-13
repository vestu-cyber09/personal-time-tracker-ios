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
        let configuration = StaticConfiguration(kind: kind, provider: TimerHomeWidgetProvider()) { _ in
            TimerHomeWidgetView()
        }
        .configurationDisplayName("Timer")
        .supportedFamilies([.systemSmall])

        if #available(iOS 17.0, *) {
            return configuration.contentMarginsDisabled()
        } else {
            return configuration
        }
    }
}

private struct TimerHomeWidgetView: View {
    private let backgroundColor = Color(red: 0.035, green: 0.035, blue: 0.04)

    var body: some View {
        widgetContainer(
            VStack(alignment: .leading, spacing: 8) {
                Text("Timer")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                ForEach(SessionTimerMode.allCases) { mode in
                    TimerHomeWidgetRow(mode: mode)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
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
            HStack(spacing: 8) {
                Image(systemName: symbolName)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 24)

                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 1, height: 24)

                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.5))
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
            .background(rowColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(title)
    }
}
