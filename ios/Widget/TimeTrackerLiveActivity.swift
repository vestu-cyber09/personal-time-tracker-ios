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
                VStack(alignment: .trailing, spacing: 2) {
                    if context.state.timerDurationSeconds != nil {
                        Text(modeLabel(for: context.state))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    elapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                        .font(.system(
                            size: context.state.timerDurationSeconds == nil ? 40 : 32,
                            weight: context.state.timerDurationSeconds == nil ? .regular : .medium,
                            design: .rounded
                        ))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(
                            width: TimerLiveActivityLayout.timeColumnWidth,
                            alignment: .trailing
                        )
                        .foregroundStyle(accent)
                }
                .frame(width: TimerLiveActivityLayout.timeColumnWidth, alignment: .trailing)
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
                    expandedElapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                        .font(.system(
                            size: 28,
                            weight: context.state.timerDurationSeconds == nil ? .medium : .semibold,
                            design: .rounded
                        ))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(accent)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .frame(maxHeight: .infinity, alignment: .center)
                }
            } compactLeading: {
                compactModeIcon(
                    state: context.state
                )
            } compactTrailing: {
                compactElapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                    .font(.system(
                        size: context.state.timerDurationSeconds == nil ? 15 : 13,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .frame(width: 50, alignment: .trailing)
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

    private func modeLabel(for state: TimerActivityAttributes.ContentState) -> String {
        state.timerDurationSeconds == nil ? "Stopwatch" : "Timer"
    }

    private func compactModeIcon(
        state: TimerActivityAttributes.ContentState
    ) -> some View {
        Group {
            if state.timerDurationSeconds == nil {
                TimerModeIcon(mode: .stopwatch)
            } else {
                TimerModeIcon(mode: .timer)
            }
        }
        .frame(
            width: TimerDialMetrics.iconSize * (state.timerDurationSeconds == nil ? 1.2 : 1),
            height: TimerDialMetrics.iconSize
        )
        .accessibilityLabel(state.timerDurationSeconds == nil ? "Stopwatch" : "Timer")
    }

    @ViewBuilder
    private func compactElapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        if state.timerDurationSeconds == nil {
            compactStopwatchTime(state: state, startedAt: startedAt)
        } else {
            elapsedTime(state: state, startedAt: startedAt)
        }
    }

    @ViewBuilder
    private func expandedElapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        if state.timerDurationSeconds == nil {
            expandedStopwatchTime(state: state, startedAt: startedAt)
        } else {
            elapsedTime(state: state, startedAt: startedAt)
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
            let formatted = TimerClockFormatter.compactStopwatch(from: state.elapsedBeforePause)
            Text(formatted)
                .accessibilityLabel("Elapsed time \(formatted)")
        } else {
            let segmentStart = state.segmentStartedAt ?? startedAt
            let effectiveStart = segmentStart.addingTimeInterval(-state.elapsedBeforePause)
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
        startedAt: Date
    ) -> some View {
        if let timerDurationSeconds = state.timerDurationSeconds {
            if state.isPaused {
                let difference = timerDurationSeconds - state.elapsedBeforePause
                Text(difference >= 0
                    ? TimerClockFormatter.timerCountdown(from: difference)
                    : "+\(TimerClockFormatter.timerCountdown(from: -difference))")
            } else {
                let segmentStart = state.segmentStartedAt ?? startedAt
                let countdownEndDate = segmentStart.addingTimeInterval(
                    timerDurationSeconds - state.elapsedBeforePause
                )
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    let remaining = TimerClockFormatter.timerRemaining(
                        duration: timerDurationSeconds,
                        elapsedBeforePause: state.elapsedBeforePause,
                        segmentStartedAt: segmentStart,
                        at: timeline.date
                    )
                    if remaining >= 0 {
                        Text(timerInterval: timeline.date...countdownEndDate, countsDown: true, showsHours: true)
                    } else {
                        HStack(spacing: 0) {
                            Text("+")
                            Text(
                                timerInterval: countdownEndDate...Date.distantFuture,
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
            let formatted = TimerClockFormatter.stopwatchSeconds(from: state.elapsedBeforePause)
            Text(formatted)
                .accessibilityLabel("Elapsed time \(formatted)")
        } else {
            let segmentStart = state.segmentStartedAt ?? startedAt
            let effectiveStart = segmentStart.addingTimeInterval(-state.elapsedBeforePause)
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
