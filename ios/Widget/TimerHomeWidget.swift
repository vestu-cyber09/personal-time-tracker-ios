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
            VStack(alignment: .leading, spacing: 6) {
                Text("Timer")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                ForEach(SessionTimerMode.allCases) { mode in
                    TimerHomeWidgetRow(mode: mode)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay {
                ContainerRelativeShape()
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
                    .allowsHitTesting(false)
            }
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

    private let rowColor = Color(red: 0.13, green: 0.13, blue: 0.145)

    var body: some View {
        Link(destination: TimerWidgetRoute.url(for: mode)) {
            HStack(spacing: 7) {
                TimerModeDialIcon(mode: mode)
                    .frame(width: 38, height: 38)

                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 1, height: 28)

                Text(title)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.5))
            }
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: 50)
            .background(rowColor, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(title)
    }
}

private struct TimerModeDialIcon: View {
    let mode: SessionTimerMode

    private var accent: Color {
        mode == .stopwatch
            ? Color(red: 64.0 / 255.0, green: 224.0 / 255.0, blue: 104.0 / 255.0)
            : .orange
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.35), lineWidth: 2)

            if mode == .timer {
                Circle()
                    .trim(from: 0, to: 0.78)
                    .stroke(accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                Capsule()
                    .fill(accent)
                    .frame(width: 2, height: 7)
                    .offset(y: -14)
                    .rotationEffect(.degrees(80))
            } else {
                RoundedRectangle(cornerRadius: 1)
                    .fill(accent)
                    .frame(width: 7, height: 2.5)
                    .offset(y: -18)

                Capsule()
                    .fill(accent)
                    .frame(width: 2, height: 12)
                    .offset(y: -5)
            }

            Circle()
                .fill(accent)
                .frame(width: 3.5, height: 3.5)
        }
        .padding(3)
        .accessibilityHidden(true)
    }
}
