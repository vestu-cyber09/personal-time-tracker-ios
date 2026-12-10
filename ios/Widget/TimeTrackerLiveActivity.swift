import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct TimeTrackerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.attributes.activity)
                        .font(.headline)
                        .lineLimit(1)
                    Text(context.attributes.category)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                elapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
            }
            .padding()
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer")
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    elapsedTime(state: context.state, startedAt: context.attributes.startedAt)
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if #available(iOS 17.0, *), context.attributes.sessionID != nil {
                        HStack(spacing: 24) {
                            Button(intent: ToggleTimerPauseIntent(activityID: context.activityID)) {
                                Image(systemName: context.state.isPaused ? "play.fill" : "pause.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .background(Color.orange, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(context.state.isPaused ? "Resume timer" : "Pause timer")

                            Button(intent: StopTimerIntent(activityID: context.activityID)) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .background(Color.white.opacity(0.18), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Stop timer")
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        EmptyView()
                    }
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
}

@main
struct TimeTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimeTrackerLiveActivity()
    }
}
