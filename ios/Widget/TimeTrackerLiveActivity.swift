import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct TimeTrackerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            HStack(spacing: 12) {
                timerControls(
                    activityID: context.activityID,
                    isPaused: context.state.isPaused,
                    sessionID: context.attributes.sessionID,
                    expandsWidth: false
                )
                Spacer(minLength: 8)
                clockStyleElapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        timerControls(
                            activityID: context.activityID,
                            isPaused: context.state.isPaused,
                            sessionID: context.attributes.sessionID,
                            expandsWidth: false
                        )
                        Spacer(minLength: 8)
                        clockStyleElapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                            .font(.system(size: 28, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(minWidth: 112, alignment: .trailing)
                            .foregroundStyle(.orange)
                    }
                    .padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.orange)
            } compactTrailing: {
                elapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 42, alignment: .trailing)
                    .foregroundStyle(.orange)
            } minimal: {
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.orange)
            }
            .keylineTint(.orange)
        }
    }

    private func elapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        let segmentStart = state.segmentStartedAt ?? startedAt
        let displayStart = segmentStart.addingTimeInterval(-state.elapsedBeforePause)
        let displayEnd = state.isPaused ? segmentStart : Date.distantFuture
        return Text(timerInterval: displayStart...displayEnd, countsDown: false)
    }

    private func clockStyleElapsedTime(
        state: TimerActivityAttributes.ContentState,
        startedAt: Date
    ) -> some View {
        let segmentStart = state.segmentStartedAt ?? startedAt
        return TimelineView(.periodic(from: .now, by: state.isPaused ? 60 : 0.1)) { context in
            let elapsed = max(
                0,
                state.elapsedBeforePause + (state.isPaused ? 0 : context.date.timeIntervalSince(segmentStart))
            )
            let totalCentiseconds = Int(elapsed * 100)
            let totalMinutes = totalCentiseconds / 6_000
            let seconds = (totalCentiseconds / 100) % 60
            let centiseconds = totalCentiseconds % 100
            let display = String(format: "%02d:%02d.%02d", totalMinutes, seconds, centiseconds)
            Text(display)
        }
    }

    @ViewBuilder
    private func timerControls(
        activityID: String,
        isPaused: Bool,
        sessionID: UUID?,
        expandsWidth: Bool
    ) -> some View {
        if #available(iOS 17.0, *), sessionID != nil {
            HStack(spacing: 8) {
                Button(intent: ToggleTimerPauseIntent(activityID: activityID)) {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        .contentTransition(.identity)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.orange)
                        .frame(width: 40, height: 40)
                        .background(Color.orange.opacity(0.18), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPaused ? "Resume timer" : "Pause timer")
                .transaction { transaction in
                    transaction.animation = nil
                    transaction.disablesAnimations = true
                }

                Button(intent: StopTimerIntent(activityID: activityID)) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.18), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop timer")
            }
            .frame(maxWidth: expandsWidth ? .infinity : nil)
        }
    }
}

@main
struct TimeTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimeTrackerLiveActivity()
    }
}
