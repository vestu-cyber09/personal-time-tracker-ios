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
                Spacer(minLength: 8)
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
                        .foregroundStyle(accent)
                }
                .frame(minWidth: 112, alignment: .trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(
                maxWidth: .infinity,
                minHeight: context.state.timerDurationSeconds == nil ? 64 : 56,
                alignment: .center
            )
            .padding(.leading, 16)
            .padding(.trailing, 16)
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
                            size: 36,
                            weight: context.state.timerDurationSeconds == nil ? .medium : .semibold,
                            design: .rounded
                        ))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .foregroundStyle(accent)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .frame(maxHeight: .infinity, alignment: .center)
                }
            } compactLeading: {
                compactDial(
                    state: context.state,
                    startedAt: context.attributes.startedAt,
                    accent: compactAccent
                )
                .frame(width: 20, height: 20)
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
                compactDial(
                    state: context.state,
                    startedAt: context.attributes.startedAt,
                    accent: compactAccent
                )
                .frame(width: 20, height: 20)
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

    @ViewBuilder
    private func compactDial(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date,
        accent: Color
    ) -> some View {
        if let duration = state.timerDurationSeconds {
            let safeDuration = max(1, duration)
            if state.isPaused {
                let remaining = max(0, safeDuration - state.elapsedBeforePause)
                CountdownDial(
                    remainingFraction: min(1, remaining / safeDuration),
                    remainingDuration: 0,
                    isRunning: false,
                    accent: accent
                )
            } else {
                let segmentStart = state.segmentStartedAt ?? startedAt
                let countdownEnd = state.countdownEndDate ??
                    segmentStart.addingTimeInterval(safeDuration - state.elapsedBeforePause)
                let remaining = max(0, countdownEnd.timeIntervalSinceNow)
                CountdownDial(
                    remainingFraction: min(1, remaining / safeDuration),
                    remainingDuration: remaining,
                    isRunning: remaining > 0,
                    accent: accent
                )
                .id(countdownEnd)
            }
        } else {
            StopwatchDial(
                elapsed: state.elapsedBeforePause,
                accent: accent,
                animatesHand: !state.isPaused,
                segmentStartedAt: state.isPaused
                    ? nil
                    : (state.segmentStartedAt ?? startedAt)
            )
        }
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
                    ? TimerClockFormatter.string(from: difference)
                    : "+\(TimerClockFormatter.string(from: -difference))")
            } else {
                let segmentStart = state.segmentStartedAt ?? startedAt
                let countdownEndDate = state.countdownEndDate ??
                    segmentStart.addingTimeInterval(timerDurationSeconds - state.elapsedBeforePause)
                if countdownEndDate > Date() {
                    Text(timerInterval: Date()...countdownEndDate, countsDown: true, showsHours: true)
                } else {
                    HStack(spacing: 0) {
                        Text("+")
                        Text(timerInterval: countdownEndDate...Date.distantFuture, countsDown: false, showsHours: true)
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
                Button(intent: ToggleTimerPauseIntent(activityID: activityID)) {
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
                        .foregroundStyle(.primary)
                        .frame(width: 50, height: 50)
                        .background(Color.primary.opacity(0.16), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop timer")
            }
            .frame(maxWidth: expandsWidth ? .infinity : nil)
        }
    }
}

enum TimerDialMetrics {
    static let iconSize: CGFloat = 18
    static let dialSize: CGFloat = 15
    static let outlineWidth: CGFloat = 1.8
    static let handWidth: CGFloat = 1.5
    static let handLength: CGFloat = 8
    static let handInnerGap: CGFloat = 1.2
    static let verticalOffset: CGFloat = 1.5
    static let handRotationPeriod: TimeInterval = 60
}

struct StopwatchDial: View {
    let elapsed: TimeInterval
    let accent: Color
    let animatesHand: Bool
    let segmentStartedAt: Date?
    @State private var rotationBaseAngle = 0.0
    @State private var rotationProgress = 0.0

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
            .rotationEffect(.degrees(
                animatesHand
                    ? rotationBaseAngle + rotationProgress
                    : elapsed * 6
            ))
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
        .onAppear {
            updateHandAnimation(isRunning: animatesHand)
        }
        .onChange(of: animatesHand) { isRunning in
            updateHandAnimation(isRunning: isRunning)
        }
        .onDisappear {
            stopHandAnimation()
        }
        .accessibilityLabel("Stopwatch")
    }

    private func updateHandAnimation(isRunning: Bool) {
        guard isRunning else {
            stopHandAnimation()
            return
        }

        let now = Date()
        let runningElapsed = elapsed +
            max(0, now.timeIntervalSince(segmentStartedAt ?? now))
        rotationBaseAngle = runningElapsed * 6
        rotationProgress = 0
        withAnimation(
            .linear(duration: TimerDialMetrics.handRotationPeriod)
                .repeatForever(autoreverses: false)
        ) {
            rotationProgress = 360
        }
    }

    private func stopHandAnimation() {
        withAnimation(nil) {
            rotationBaseAngle = 0
            rotationProgress = 0
        }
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
