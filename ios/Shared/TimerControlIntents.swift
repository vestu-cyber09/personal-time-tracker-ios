import ActivityKit
import AppIntents
import Foundation
import UserNotifications

enum TimerAlarmStyle: String, CaseIterable, Codable, Hashable, Identifiable {
    case vibration
    case soft
    case clock
    case sea

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vibration:
            return "Vibration only"
        case .soft:
            return "Soft sound"
        case .clock:
            return "Hard clock sound"
        case .sea:
            return "Sea sound"
        }
    }

    var soundFileName: String? {
        switch self {
        case .vibration:
            return nil
        case .soft:
            return "TimerAlarm.wav"
        case .clock:
            return "TimerClockAlarm.wav"
        case .sea:
            return "TimerSeaAlarm.wav"
        }
    }
}

enum TimerAlarmNotifications {
    static let alarmStyleKey = "timerAlarmStyle"
    static var selectedStyle: TimerAlarmStyle {
        UserDefaults.standard.string(forKey: alarmStyleKey)
            .flatMap(TimerAlarmStyle.init(rawValue:)) ?? .soft
    }

    static func cancel(sessionID: String) {
        let identifier = identifier(for: sessionID)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    static func identifier(for sessionID: String) -> String {
        "timer-alarm-\(sessionID)"
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}

enum TimerActivityControlError: LocalizedError {
    case liveActivityNotFound
    case sessionIdentifierMissing

    var errorDescription: String? {
        switch self {
        case .liveActivityNotFound:
            return "The timer Live Activity is no longer available."
        case .sessionIdentifierMissing:
            return "This timer needs to be restarted before its Live Activity controls can be used."
        }
    }
}

@MainActor
enum TimerActivityController {
    static func togglePause(
        sessionID: UUID,
        activity: Activity<TimerActivityAttributes>?
    ) async throws -> TrackedSession {
        guard var session = try TimerPersistence.loadActiveSession(),
              UUID(uuidString: session.id) == sessionID else {
            throw TimerPersistenceError.activeSessionNotFound
        }

        let now = Date()
        let state: TimerActivityAttributes.ContentState
        let alarmStyle = activity?.content.state.alarmStyle ??
            TimerAlarmNotifications.selectedStyle
        if session.isPaused {
            if !session.segments.isEmpty {
                session.segments.append(TrackedSegment(startedAt: now))
            }
            session.pausedAt = nil
            session.lastResumedAt = now
            state = TimerActivityAttributes.ContentState(
                isPaused: false,
                elapsedBeforePause: session.elapsedBeforePause,
                segmentStartedAt: now,
                timerDurationSeconds: timerDurationSeconds(for: session),
                countdownEndDate: countdownEndDate(for: session, resumingAt: now),
                alarmStyle: alarmStyle
            )
            try TimerPersistence.enqueue(TimerSyncAction(
                id: UUID().uuidString,
                type: .resume,
                sessionID: session.id,
                timestamp: now
            ))
        } else {
            if let openSegmentIndex = session.segments.lastIndex(where: { $0.endedAt == nil }) {
                session.segments[openSegmentIndex].endedAt = now
                session.elapsedBeforePause = session.elapsed(at: now)
            } else {
                let segmentStart = session.lastResumedAt ?? session.startedAt
                session.elapsedBeforePause += max(0, now.timeIntervalSince(segmentStart))
            }
            session.pausedAt = now
            session.lastResumedAt = nil
            state = TimerActivityAttributes.ContentState(
                isPaused: true,
                elapsedBeforePause: session.elapsedBeforePause,
                segmentStartedAt: now,
                timerDurationSeconds: timerDurationSeconds(for: session),
                alarmStyle: alarmStyle
            )
            try TimerPersistence.enqueue(TimerSyncAction(
                id: UUID().uuidString,
                type: .pause,
                sessionID: session.id,
                timestamp: now
            ))
        }

        let activeSessionData = try TimerPersistence.encodeActiveSession(session)
        UserDefaults.standard.set(activeSessionData, forKey: TimerPersistence.activeSessionKey)
        if let activity {
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
        if session.isPaused {
            TimerAlarmNotifications.cancel(sessionID: session.id)
        }
        return session
    }

    static func stop(
        sessionID: UUID,
        activity: Activity<TimerActivityAttributes>?
    ) async throws -> TrackedSession {
        let now = Date()
        let completedSession = try TimerPersistence.completeActiveSession(id: sessionID, at: now)
        if let activity {
            let finalState = TimerActivityAttributes.ContentState(
                isPaused: true,
                elapsedBeforePause: completedSession.duration,
                segmentStartedAt: now,
                timerDurationSeconds: timerDurationSeconds(for: completedSession)
            )
            await activity.end(
                ActivityContent(state: finalState, staleDate: nil),
                dismissalPolicy: .immediate
            )
        }
        TimerAlarmNotifications.cancel(sessionID: completedSession.id)
        return completedSession
    }

    static func togglePause(activityID: String) async throws {
        let activity = try findActivity(id: activityID)
        guard let sessionID = activity.attributes.sessionID else {
            throw TimerActivityControlError.sessionIdentifierMissing
        }
        _ = try await togglePause(sessionID: sessionID, activity: activity)
    }

    static func stop(activityID: String) async throws {
        let activity = try findActivity(id: activityID)
        guard let sessionID = activity.attributes.sessionID else {
            throw TimerActivityControlError.sessionIdentifierMissing
        }
        _ = try await stop(sessionID: sessionID, activity: activity)
    }

    private static func findActivity(id: String) throws -> Activity<TimerActivityAttributes> {
        guard let activity = Activity<TimerActivityAttributes>.activities.first(where: { $0.id == id }),
              activity.activityState == .active || activity.activityState == .stale else {
            throw TimerActivityControlError.liveActivityNotFound
        }
        return activity
    }

    private static func timerDurationSeconds(for session: TrackedSession) -> TimeInterval? {
        guard session.timerMode == .timer,
              let seconds = session.estimatedDurationSeconds else {
            return nil
        }
        return TimeInterval(seconds)
    }

    private static func countdownEndDate(
        for session: TrackedSession,
        resumingAt date: Date
    ) -> Date? {
        guard let timerDurationSeconds = timerDurationSeconds(for: session) else { return nil }
        return date.addingTimeInterval(timerDurationSeconds - session.elapsedBeforePause)
    }
}

@available(iOS 17.0, *)
struct ToggleTimerPauseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pause or resume timer"

    @Parameter(title: "Activity ID")
    var activityID: String

    init() {
        activityID = ""
    }

    init(activityID: String) {
        self.activityID = activityID
    }

    func perform() async throws -> some IntentResult {
        try await TimerActivityController.togglePause(activityID: activityID)
        return .result()
    }
}

@available(iOS 17.0, *)
struct StopTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop timer"

    @Parameter(title: "Activity ID")
    var activityID: String

    init() {
        activityID = ""
    }

    init(activityID: String) {
        self.activityID = activityID
    }

    func perform() async throws -> some IntentResult {
        try await TimerActivityController.stop(activityID: activityID)
        return .result()
    }
}
