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
                            size: context.state.timerDurationSeconds == nil ? 38 : 32,
                            weight: context.state.timerDurationSeconds == nil ? .semibold : .medium,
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
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .center)
            .padding(.horizontal, 16)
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
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .foregroundStyle(accent)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .frame(maxHeight: .infinity, alignment: .center)
                        .padding(.trailing, 8)
                }
            } compactLeading: {
                compactDial(
                    state: context.state,
                    startedAt: context.attributes.startedAt,
                    accent: compactAccent
                )
                .offset(x: -3)
            } compactTrailing: {
                compactElapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .frame(width: 58, alignment: .trailing)
                    .foregroundStyle(compactAccent)
            } minimal: {
                compactDial(
                    state: context.state,
                    startedAt: context.attributes.startedAt,
                    accent: compactAccent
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
        } else if state.isPaused {
            StopwatchDial(
                elapsedBeforePause: state.elapsedBeforePause,
                segmentStartedAt: state.segmentStartedAt ?? startedAt,
                isRunning: false,
                accent: accent
            )
            .id(state.elapsedBeforePause)
        } else {
            let segmentStart = state.segmentStartedAt ?? startedAt
            StopwatchDial(
                elapsedBeforePause: state.elapsedBeforePause,
                segmentStartedAt: segmentStart,
                isRunning: true,
                accent: accent
            )
            .id(segmentStart)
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
        let segmentStart = state.segmentStartedAt ?? startedAt
        return TimelineView(
            .periodic(from: .now, by: state.isPaused ? 60 : 0.01)
        ) { context in
            let elapsed = state.isPaused
                ? state.elapsedBeforePause
                : max(0, state.elapsedBeforePause + context.date.timeIntervalSince(segmentStart))
            let formatted = TimerClockFormatter.expandedStopwatch(from: elapsed)

            Text(formatted)
                .accessibilityLabel("Elapsed time \(formatted)")
        }
    }

    private func compactStopwatchTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        let segmentStart = state.segmentStartedAt ?? startedAt
        return TimelineView(
            .periodic(from: .now, by: state.isPaused ? 60 : 0.01)
        ) { context in
            let elapsed = state.isPaused
                ? state.elapsedBeforePause
                : max(0, state.elapsedBeforePause + context.date.timeIntervalSince(segmentStart))
            let parts = TimerClockFormatter.compactStopwatch(from: elapsed)
                .split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)

            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(String(parts.first ?? "00:00"))
                Text(String(parts.last ?? "00"))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .baselineOffset(5)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Elapsed time \(TimerClockFormatter.compactStopwatch(from: elapsed))")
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

    private func stopwatchTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        let segmentStart = state.segmentStartedAt ?? startedAt
        return TimelineView(
            .periodic(from: .now, by: state.isPaused ? 60 : 0.01)
        ) { context in
            let elapsed = state.isPaused
                ? state.elapsedBeforePause
                : max(0, state.elapsedBeforePause + context.date.timeIntervalSince(segmentStart))
            let formatted = TimerClockFormatter.expandedStopwatch(from: elapsed)
            Text(formatted)
                .accessibilityLabel("Elapsed time \(formatted)")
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

struct CountdownDial: View {
    let remainingFraction: Double
    let remainingDuration: TimeInterval
    let isRunning: Bool
    let accent: Color
    @State private var displayedProgress: Double

    init(
        remainingFraction: Double,
        remainingDuration: TimeInterval,
        isRunning: Bool,
        accent: Color
    ) {
        self.remainingFraction = remainingFraction
        self.remainingDuration = remainingDuration
        self.isRunning = isRunning
        self.accent = accent
        _displayedProgress = State(initialValue: remainingFraction)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.28), lineWidth: 1.5)
            Circle()
                .trim(from: 0, to: displayedProgress)
                .stroke(accent, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Capsule()
                .fill(accent)
                .frame(width: 1.3, height: 5)
                .offset(y: -2.5)
                .rotationEffect(.degrees(-360 * (1 - displayedProgress)))
            Circle()
                .fill(accent)
                .frame(width: 2.4, height: 2.4)
        }
        .frame(width: 18, height: 18)
        .onAppear {
            guard isRunning, remainingDuration > 0 else { return }
            withAnimation(.linear(duration: remainingDuration)) {
                displayedProgress = 0
            }
        }
        .accessibilityLabel("Timer progress")
    }
}

private struct StopwatchDial: View {
    let elapsedBeforePause: TimeInterval
    let segmentStartedAt: Date
    let isRunning: Bool
    let accent: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: isRunning ? 0.05 : 60)) { context in
            let elapsed = isRunning
                ? max(0, elapsedBeforePause + context.date.timeIntervalSince(segmentStartedAt))
                : elapsedBeforePause
            let handRotation = (elapsed.truncatingRemainder(dividingBy: 60) / 60) * 360

            ZStack {
                Circle()
                    .stroke(accent, lineWidth: 2.4)
                RoundedRectangle(cornerRadius: 1)
                    .fill(accent)
                    .frame(width: 4.5, height: 2.8)
                    .offset(y: -10)
                Capsule()
                    .fill(accent)
                    .frame(width: 2.2, height: 4)
                    .offset(x: 5.5, y: -8)
                    .rotationEffect(.degrees(45))
                Capsule()
                    .fill(accent)
                    .frame(width: 2, height: 7)
                    .offset(y: -3.5)
                    .rotationEffect(.degrees(handRotation))
                Circle()
                    .fill(accent)
                    .frame(width: 3, height: 3)
            }
            .frame(width: 20, height: 20)
        }
        .accessibilityLabel("Stopwatch")
    }
}

@main
struct TimeTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimeTrackerLiveActivity()
        TimerHomeWidget()
    }
}
