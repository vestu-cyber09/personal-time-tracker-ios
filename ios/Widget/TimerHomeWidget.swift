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
        .configurationDisplayName("Session")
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
                Text("Session")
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
            if mode == .timer {
                rowContent(showsChevron: false)
            } else {
                ViewThatFits(in: .horizontal) {
                    rowContent(showsChevron: true)
                    rowContent(showsChevron: false)
                }
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(title)
    }

    private func rowContent(showsChevron: Bool) -> some View {
        HStack(spacing: 8) {
            TimerModeIcon(mode: mode)

            Rectangle()
                .fill(Color.white.opacity(0.28))
                .frame(width: 1, height: 22)

            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.95)
                .layoutPriority(1)

            Spacer(minLength: 0)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.5))
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 50, maxHeight: 50)
        .background(rowColor, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}

private enum StopwatchSVGGeometry {
    static let viewBoxHeight: CGFloat = 297.5708
    static let faceDiameter: CGFloat = 233.05
    static let ringThickness: CGFloat = 18.18
    static let handWidth: CGFloat = 16.07
    static let handHeight: CGFloat = 88.40
    static let handCenterOffset: CGFloat = -31.74

    private static var pointScale: CGFloat {
        TimerDialMetrics.iconSize / viewBoxHeight
    }

    static var dialPathDiameter: CGFloat {
        (faceDiameter - ringThickness) * pointScale
    }

    static var outlineWidth: CGFloat {
        ringThickness * pointScale
    }

    static var scaledHandWidth: CGFloat {
        handWidth * pointScale
    }

    static var scaledHandHeight: CGFloat {
        handHeight * pointScale
    }

    static var scaledHandCenterOffset: CGFloat {
        handCenterOffset * pointScale
    }
}

struct TimerModeIcon: View {
    let mode: SessionTimerMode

    @ViewBuilder
    private var glyph: some View {
        if mode == .stopwatch {
            Image("StopwatchIslandIcon")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.orange)
        } else {
            ZStack {
                Circle()
                    .stroke(.orange, lineWidth: StopwatchSVGGeometry.outlineWidth)
                    .frame(
                        width: StopwatchSVGGeometry.dialPathDiameter,
                        height: StopwatchSVGGeometry.dialPathDiameter
                    )
                Capsule()
                    .fill(.orange)
                    .frame(
                        width: StopwatchSVGGeometry.scaledHandWidth,
                        height: StopwatchSVGGeometry.scaledHandHeight
                    )
                    .offset(y: StopwatchSVGGeometry.scaledHandCenterOffset)
            }
            .frame(width: TimerDialMetrics.iconSize, height: TimerDialMetrics.iconSize)
        }
    }

    var body: some View {
        ZStack {
            // Slightly offset copies add weight without altering the vector shape.
            glyph
            glyph.offset(x: -0.35)
            glyph.offset(x: 0.35)
            glyph.offset(y: -0.35)
            glyph.offset(y: 0.35)
        }
        .frame(width: TimerDialMetrics.iconSize, height: TimerDialMetrics.iconSize)
        .scaleEffect(0.9)
        .frame(width: TimerDialMetrics.iconSize, height: TimerDialMetrics.iconSize)
        .offset(y: mode == .stopwatch ? TimerDialMetrics.verticalOffset : 0)
        .accessibilityHidden(true)
    }
}
