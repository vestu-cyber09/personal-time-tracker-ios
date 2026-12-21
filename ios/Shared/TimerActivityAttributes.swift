import ActivityKit
import Foundation

struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var isPaused: Bool
        var elapsedBeforePause: TimeInterval
        var taskElapsedBeforePause: TimeInterval
        var segmentStartedAt: Date?
        var timerDurationSeconds: TimeInterval?
        var countdownEndDate: Date?
        var isOvertime: Bool
        var alarmStyle: TimerAlarmStyle

        init(
            isPaused: Bool = false,
            elapsedBeforePause: TimeInterval = 0,
            taskElapsedBeforePause: TimeInterval? = nil,
            segmentStartedAt: Date? = nil,
            timerDurationSeconds: TimeInterval? = nil,
            countdownEndDate: Date? = nil,
            isOvertime: Bool = false,
            alarmStyle: TimerAlarmStyle = .vibration
        ) {
            self.isPaused = isPaused
            self.elapsedBeforePause = elapsedBeforePause
            self.taskElapsedBeforePause = taskElapsedBeforePause ?? elapsedBeforePause
            self.segmentStartedAt = segmentStartedAt
            self.timerDurationSeconds = timerDurationSeconds
            self.countdownEndDate = countdownEndDate
            self.isOvertime = isOvertime
            self.alarmStyle = alarmStyle
        }

        private enum CodingKeys: String, CodingKey {
            case isPaused
            case elapsedBeforePause
            case taskElapsedBeforePause
            case segmentStartedAt
            case timerDurationSeconds
            case countdownEndDate
            case isOvertime
            case alarmStyle
        }

        private enum LegacyCodingKeys: String, CodingKey {
            case alarmSoundEnabled
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            isPaused = try values.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
            elapsedBeforePause = try values.decodeIfPresent(TimeInterval.self, forKey: .elapsedBeforePause) ?? 0
            taskElapsedBeforePause = try values.decodeIfPresent(
                TimeInterval.self,
                forKey: .taskElapsedBeforePause
            ) ?? elapsedBeforePause
            segmentStartedAt = try values.decodeIfPresent(Date.self, forKey: .segmentStartedAt)
            timerDurationSeconds = try values.decodeIfPresent(TimeInterval.self, forKey: .timerDurationSeconds)
            countdownEndDate = try values.decodeIfPresent(Date.self, forKey: .countdownEndDate)
            isOvertime = try values.decodeIfPresent(Bool.self, forKey: .isOvertime) ?? false
            if let storedStyle = try values.decodeIfPresent(TimerAlarmStyle.self, forKey: .alarmStyle) {
                alarmStyle = storedStyle
            } else {
                let legacyValues = try decoder.container(keyedBy: LegacyCodingKeys.self)
                if let legacySoundEnabled = try legacyValues.decodeIfPresent(
                    Bool.self,
                    forKey: .alarmSoundEnabled
                ) {
                    alarmStyle = legacySoundEnabled ? .softTwo : .vibration
                } else {
                    alarmStyle = .vibration
                }
            }
        }
    }

    let activity: String
    let category: String
    let startedAt: Date
    let sessionID: UUID?
    let taskID: String?

    init(
        activity: String,
        category: String,
        startedAt: Date,
        sessionID: UUID?,
        taskID: String? = nil
    ) {
        self.activity = activity
        self.category = category
        self.startedAt = startedAt
        self.sessionID = sessionID
        self.taskID = taskID
    }
}
