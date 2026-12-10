import ActivityKit
import Foundation

struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var isPaused: Bool
        var elapsedBeforePause: TimeInterval
        var segmentStartedAt: Date?

        init(isPaused: Bool = false, elapsedBeforePause: TimeInterval = 0, segmentStartedAt: Date? = nil) {
            self.isPaused = isPaused
            self.elapsedBeforePause = elapsedBeforePause
            self.segmentStartedAt = segmentStartedAt
        }

        private enum CodingKeys: String, CodingKey {
            case isPaused
            case elapsedBeforePause
            case segmentStartedAt
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            isPaused = try values.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
            elapsedBeforePause = try values.decodeIfPresent(TimeInterval.self, forKey: .elapsedBeforePause) ?? 0
            segmentStartedAt = try values.decodeIfPresent(Date.self, forKey: .segmentStartedAt)
        }
    }

    let activity: String
    let category: String
    let startedAt: Date
    let sessionID: UUID?
}
