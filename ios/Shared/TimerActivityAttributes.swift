import ActivityKit
import Foundation

struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {}

    let activity: String
    let category: String
    let startedAt: Date
}
