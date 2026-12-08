import ActivityKit
import Foundation

struct TimeTrackingAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let startedAt: Date
    }

    let trackingID: String
    let activityDescription: String
    let category: String
}
