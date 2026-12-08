import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

struct TimeTrackerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimeTrackingAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                Text(context.attributes.activityDescription)
                    .font(.headline)
                    .lineLimit(1)
                HStack {
                    Text(context.attributes.category)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(context.state.startedAt, style: .timer)
                        .monospacedDigit()
                }
                .font(.subheadline)
            }
            .padding()
            .activityBackgroundTint(Color(uiColor: .systemBackground))
            .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer")
                        .font(.title2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.startedAt, style: .timer)
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.attributes.activityDescription)
                            .font(.headline)
                            .lineLimit(1)
                        Text(context.attributes.category)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: "timer")
            } compactTrailing: {
                Text(context.state.startedAt, style: .timer)
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "timer")
            }
            .keylineTint(.green)
        }
    }
}

@main
struct TimeTrackerLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        TimeTrackerLiveActivity()
    }
}
