import ActivityKit
import Foundation

struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var isPaused: Bool
        var elapsedBeforePause: TimeInterval
        var segmentStartedAt: Date?
        var timerDurationSeconds: TimeInterval?
        var countdownEndDate: Date?
        var alarmSoundEnabled: Bool

        init(
            isPaused: Bool = false,
            elapsedBeforePause: TimeInterval = 0,
            segmentStartedAt: Date? = nil,
            timerDurationSeconds: TimeInterval? = nil,
            countdownEndDate: Date? = nil,
            alarmSoundEnabled: Bool = true
        ) {
            self.isPaused = isPaused
            self.elapsedBeforePause = elapsedBeforePause
            self.segmentStartedAt = segmentStartedAt
            self.timerDurationSeconds = timerDurationSeconds
            self.countdownEndDate = countdownEndDate
            self.alarmSoundEnabled = alarmSoundEnabled
        }

        private enum CodingKeys: String, CodingKey {
            case isPaused
            case elapsedBeforePause
            case segmentStartedAt
            case timerDurationSeconds
            case countdownEndDate
            case alarmSoundEnabled
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            isPaused = try values.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
            elapsedBeforePause = try values.decodeIfPresent(TimeInterval.self, forKey: .elapsedBeforePause) ?? 0
            segmentStartedAt = try values.decodeIfPresent(Date.self, forKey: .segmentStartedAt)
            timerDurationSeconds = try values.decodeIfPresent(TimeInterval.self, forKey: .timerDurationSeconds)
            countdownEndDate = try values.decodeIfPresent(Date.self, forKey: .countdownEndDate)
            alarmSoundEnabled = try values.decodeIfPresent(Bool.self, forKey: .alarmSoundEnabled) ?? true
        }
    }

    let activity: String
    let category: String
    let startedAt: Date
    let sessionID: UUID?
}
