import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct TimeTrackerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            let accent = activityAccent(for: context.state)
            HStack(alignment: .center, spacing: 12) {
                timerControls(
                    activityID: context.activityID,
                    isPaused: context.state.isPaused,
                    sessionID: context.attributes.sessionID,
                    accent: accent,
                    expandsWidth: false
                )
                .frame(width: 108, alignment: .leading)
                Spacer(minLength: 12)
                fixedTimerText(width: TimerLiveActivityLayout.timeColumnWidth) {
                    elapsedTime(
                        state: context.state,
                        startedAt: context.attributes.startedAt,
                        isStale: context.isStale
                    )
                }
                .font(.system(
                    size: context.state.timerDurationSeconds == nil ? 40 : 32,
                    weight: context.state.timerDurationSeconds == nil ? .regular : .medium,
                    design: .rounded
                ))
                .minimumScaleFactor(0.55)
                .foregroundStyle(accent)
                .padding(.trailing, context.state.isPaused ? 16 : 0)
            }
            .frame(
                maxWidth: .infinity,
                minHeight: context.state.timerDurationSeconds == nil ? 64 : 56,
                alignment: .leading
            )
            .padding(.leading, 16)
            .activityBackgroundTint(Color(uiColor: .systemBackground))
            .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            let accent = Color.orange
            let compactAccent = Color.orange
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    timerControls(
                        activityID: context.activityID,
                        isPaused: context.state.isPaused,
                        sessionID: context.attributes.sessionID,
                        accent: accent,
                        expandsWidth: false
                    )
                    .frame(maxHeight: .infinity, alignment: .center)
                    .padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    fixedTimerText(width: TimerLiveActivityLayout.expandedTimeColumnWidth) {
                        expandedElapsedTime(
                            state: context.state,
                            startedAt: context.attributes.startedAt,
                            isStale: context.isStale
                        )
                    }
                    .font(.system(
                        size: 28,
                        weight: context.state.timerDurationSeconds == nil ? .medium : .semibold,
                        design: .rounded
                    ))
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                }
            } compactLeading: {
                compactModeIcon(
                    state: context.state
                )
            } compactTrailing: {
                fixedTimerText(width: TimerLiveActivityLayout.compactTimeColumnWidth) {
                    compactElapsedTime(
                        state: context.state,
                        startedAt: context.attributes.startedAt,
                        isStale: context.isStale
                    )
                }
                .font(.system(
                    size: context.state.timerDurationSeconds == nil ? 15 : 13,
                    weight: .semibold,
                    design: .rounded
                ))
                .minimumScaleFactor(0.45)
                .foregroundStyle(compactAccent)
            } minimal: {
                compactModeIcon(
                    state: context.state
                )
            }
            .keylineTint(compactAccent.opacity(0.35))
        }
    }

    private func activityAccent(for _: TimerActivityAttributes.ContentState) -> Color {
        .orange
    }

    private func compactModeIcon(
        state: TimerActivityAttributes.ContentState
    ) -> some View {
        Image(systemName: state.timerDurationSeconds == nil ? "stopwatch" : "timer")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.orange)
            .frame(width: TimerDialMetrics.iconSize, height: TimerDialMetrics.iconSize)
            .accessibilityLabel(
                state.timerDurationSeconds == nil ? "Stopwatch" : "Timer"
            )
    }

    private func fixedTimerText<Content: View>(
        width: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack(alignment: .trailing) {
            Text("+888:88:88")
                .hidden()
                .accessibilityHidden(true)
            content()
        }
        .frame(width: width, alignment: .trailing)
        .monospacedDigit()
        .lineLimit(1)
    }

    @ViewBuilder
    private func compactElapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date,
        isStale: Bool
    ) -> some View {
        if state.timerDurationSeconds == nil {
            compactStopwatchTime(state: state, startedAt: startedAt)
        } else {
            elapsedTime(state: state, startedAt: startedAt, isStale: isStale)
        }
    }

    @ViewBuilder
    private func expandedElapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date,
        isStale: Bool
    ) -> some View {
        if state.timerDurationSeconds == nil {
            expandedStopwatchTime(state: state, startedAt: startedAt)
        } else {
            elapsedTime(state: state, startedAt: startedAt, isStale: isStale)
        }
    }

    private func expandedStopwatchTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        stopwatchTime(state: state, startedAt: startedAt)
    }

    @ViewBuilder
    private func compactStopwatchTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        if state.isPaused {
            let formatted = TimerClockFormatter.compactStopwatch(from: state.taskElapsedBeforePause)
            Text(formatted)
                .accessibilityLabel("Elapsed time \(formatted)")
        } else {
            let segmentStart = state.segmentStartedAt ?? startedAt
            let effectiveStart = segmentStart.addingTimeInterval(-state.taskElapsedBeforePause)
            Text(
                timerInterval: effectiveStart...Date.distantFuture,
                countsDown: false,
                showsHours: true
            )
            .accessibilityLabel("Elapsed time")
        }
    }

    @ViewBuilder
    private func elapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date,
        isStale: Bool
    ) -> some View {
        if let timerDurationSeconds = state.timerDurationSeconds {
            if state.isPaused {
                let difference = timerDurationSeconds - state.elapsedBeforePause
                Text(TimerClockFormatter.timerDisplay(from: difference))
            } else {
                let segmentStart = state.segmentStartedAt ?? startedAt
                let endDate = state.countdownEndDate
                    ?? segmentStart.addingTimeInterval(timerDurationSeconds - state.elapsedBeforePause)
                if isStale {
                    Text("+") + Text(
                        timerInterval: endDate...Date.distantFuture,
                        countsDown: false,
                        showsHours: true
                    )
                } else {
                    let now = Date.now
                    TimelineView(.explicit(
                        TimerCountdownTimeline.refreshDates(now: now, endDate: endDate)
                    )) { timeline in
                        if timeline.date < endDate {
                            Text(
                                timerInterval: segmentStart...endDate,
                                countsDown: true,
                                showsHours: true
                            )
                        } else {
                            Text("+") + Text(
                                timerInterval: endDate...Date.distantFuture,
                                countsDown: false,
                                showsHours: true
                            )
                        }
                    }
                }
            }
        } else {
            stopwatchTime(state: state, startedAt: startedAt)
        }
    }

    @ViewBuilder
    private func stopwatchTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        if state.isPaused {
            let formatted = TimerClockFormatter.stopwatchSeconds(from: state.taskElapsedBeforePause)
            Text(formatted)
                .accessibilityLabel("Elapsed time \(formatted)")
        } else {
            let segmentStart = state.segmentStartedAt ?? startedAt
            let effectiveStart = segmentStart.addingTimeInterval(-state.taskElapsedBeforePause)
            Text(
                timerInterval: effectiveStart...Date.distantFuture,
                countsDown: false,
                showsHours: true
            )
            .accessibilityLabel("Elapsed time")
        }
    }

    @ViewBuilder
    private func timerControls(
        activityID: String,
        isPaused: Bool,
        sessionID: UUID?,
        accent: Color,
        expandsWidth: Bool
    ) -> some View {
        if #available(iOS 17.0, *), sessionID != nil {
            HStack(spacing: 8) {
                Button(intent: SetTimerPauseIntent(activityID: activityID, isPaused: !isPaused)) {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        .contentTransition(.identity)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(width: 50, height: 50)
                        .background(accent.opacity(0.2), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPaused ? "Resume timer" : "Pause timer")
                .transaction { transaction in
                    transaction.animation = nil
                    transaction.disablesAnimations = true
                }

                Button(intent: StopTimerIntent(activityID: activityID)) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 50, height: 50)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop timer")
            }
            .frame(maxWidth: expandsWidth ? .infinity : nil)
        }
    }
}

enum TimerDialMetrics {
    static let iconSize: CGFloat = 20
    static let dialSize: CGFloat = 15
    static let outlineWidth: CGFloat = 2.2
    static let handWidth: CGFloat = 1.8
    static let handLength: CGFloat = 8
    static let handInnerGap: CGFloat = 1.2
    static let verticalOffset: CGFloat = 1.5
}

private enum TimerLiveActivityLayout {
    static let timeColumnWidth: CGFloat = 160
    static let expandedTimeColumnWidth: CGFloat = 96
    static let compactTimeColumnWidth: CGFloat = 50
}

struct StopwatchDial: View {
    let elapsed: TimeInterval
    let accent: Color
    let animatesHand: Bool
    let segmentStartedAt: Date?

    init(
        elapsed: TimeInterval,
        accent: Color,
        animatesHand: Bool = false,
        segmentStartedAt: Date? = nil
    ) {
        self.elapsed = elapsed
        self.accent = accent
        self.animatesHand = animatesHand
        self.segmentStartedAt = segmentStartedAt
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !animatesHand)) { context in
            let displayedElapsed = elapsed +
                (animatesHand
                    ? max(0, context.date.timeIntervalSince(segmentStartedAt ?? context.date))
                    : 0)

            ZStack {
                ZStack {
                    Circle()
                        .stroke(accent, lineWidth: TimerDialMetrics.outlineWidth)
                    Capsule()
                        .fill(accent)
                        .frame(
                            width: TimerDialMetrics.handWidth,
                            height: TimerDialMetrics.dialSize / 2 -
                                TimerDialMetrics.handInnerGap
                        )
                        .offset(
                            y: -(TimerDialMetrics.dialSize / 2 +
                                TimerDialMetrics.handInnerGap) / 2
                        )
                }
                .frame(width: TimerDialMetrics.dialSize, height: TimerDialMetrics.dialSize)
                .rotationEffect(.degrees(displayedElapsed * 6))
                .transaction { transaction in
                    transaction.animation = nil
                    transaction.disablesAnimations = true
                }
                .offset(y: TimerDialMetrics.verticalOffset)

                Capsule()
                    .fill(accent)
                    .frame(width: 1.4, height: 2.2)
                    .offset(y: -6.7)
                Capsule()
                    .fill(accent)
                    .frame(width: 3.2, height: 1.5)
                    .offset(y: -8.1)
                Capsule()
                    .fill(accent)
                    .frame(width: 2.4, height: 1.4)
                    .rotationEffect(.degrees(-45))
                    .offset(x: 5.2, y: -4.1)
            }
            .frame(width: TimerDialMetrics.iconSize, height: TimerDialMetrics.iconSize)
        }
        .accessibilityLabel("Stopwatch")
    }
}

struct CountdownDial: View {
    let remainingFraction: Double
    let remainingDuration: TimeInterval
    let isRunning: Bool
    let accent: Color
    let strokeScale: CGFloat
    private let renderedAt: Date

    init(
        remainingFraction: Double,
        remainingDuration: TimeInterval,
        isRunning: Bool,
        accent: Color,
        strokeScale: CGFloat = 1
    ) {
        self.remainingFraction = remainingFraction
        self.remainingDuration = remainingDuration
        self.isRunning = isRunning
        self.accent = accent
        self.strokeScale = strokeScale
        renderedAt = Date()
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isRunning)) { context in
            let totalDuration = remainingFraction > 0
                ? remainingDuration / remainingFraction
                : 0
            let remainingAtRender = remainingDuration -
                max(0, context.date.timeIntervalSince(renderedAt))
            let displayedProgress = isRunning && totalDuration > 0
                ? min(1, max(0, remainingAtRender / totalDuration))
                : remainingFraction

            ZStack {
                Circle()
                    .stroke(
                        accent.opacity(0.28),
                        lineWidth: TimerDialMetrics.outlineWidth * strokeScale
                    )
                    .frame(width: TimerDialMetrics.dialSize, height: TimerDialMetrics.dialSize)
                Circle()
                    .trim(from: 0, to: displayedProgress)
                    .stroke(
                        accent,
                        style: StrokeStyle(
                            lineWidth: TimerDialMetrics.outlineWidth * strokeScale,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: TimerDialMetrics.dialSize, height: TimerDialMetrics.dialSize)
                Capsule()
                    .fill(accent)
                    .frame(
                        width: TimerDialMetrics.handWidth * strokeScale,
                        height: (TimerDialMetrics.handLength - TimerDialMetrics.handInnerGap) * strokeScale
                    )
                    .offset(
                        y: -(TimerDialMetrics.handLength + TimerDialMetrics.handInnerGap) *
                            strokeScale / 2
                    )
                    .rotationEffect(.degrees(-360 * (1 - displayedProgress)))
            }
            .frame(width: TimerDialMetrics.iconSize, height: TimerDialMetrics.iconSize)
            .animation(
                isRunning ? .linear(duration: 1.0 / 30.0) : nil,
                value: displayedProgress
            )
        }
        .accessibilityLabel("Timer progress")
    }
}

@main
struct TimeTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimeTrackerLiveActivity()
        TimerHomeWidget()
    }
}
