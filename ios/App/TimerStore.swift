import ActivityKit
import Combine
import Foundation

enum ActivityCategory: String, CaseIterable, Codable, Identifiable {
    case business = "Business"
    case studies = "Studies"
    case entertainment = "Entertainment"
    case personal = "Personal"
    case other = "Other"

    var id: String { rawValue }
}

struct TrackedSession: Codable, Identifiable {
    let id: UUID
    let activity: String
    let category: ActivityCategory
    let startedAt: Date
    var endedAt: Date?

    var duration: TimeInterval {
        max(0, (endedAt ?? Date()).timeIntervalSince(startedAt))
    }
}

@MainActor
final class TimerStore: ObservableObject {
    @Published private(set) var sessions: [TrackedSession] = []
    @Published private(set) var activeSession: TrackedSession?
    @Published var errorMessage: String?

    private let sessionsKey = "trackedSessions"
    private let activeSessionKey = "activeTrackedSession"
    private var liveActivity: Activity<TimerActivityAttributes>?

    init() {
        restoreSessions()
        restoreActiveSession()
    }

    func start(activity: String, category: ActivityCategory) {
        let trimmedActivity = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedActivity.isEmpty else {
            errorMessage = "Enter an activity before starting the timer."
            return
        }
        guard activeSession == nil else {
            errorMessage = "A timer is already running."
            return
        }
        guard activeLiveActivity == nil else {
            errorMessage = "Another timer Live Activity is already active. Stop it before starting a new one."
            return
        }

        let startDate = Date()
        let session = TrackedSession(
            id: UUID(),
            activity: trimmedActivity,
            category: category,
            startedAt: startDate,
            endedAt: nil
        )
        let attributes = TimerActivityAttributes(
            activity: trimmedActivity,
            category: category.rawValue,
            startedAt: startDate
        )

        activeSession = session
        saveState()

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = "The timer started, but Live Activities are turned off in Settings."
            return
        }

        do {
            liveActivity = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: .init(), staleDate: nil),
                pushType: nil
            )
        } catch {
            errorMessage = "The timer started, but its Live Activity could not start: \(error.localizedDescription)"
        }
    }

    func stop() async {
        guard let session = activeSession else {
            errorMessage = "There is no running timer to stop."
            return
        }

        var completedSession = session
        completedSession.endedAt = Date()
        sessions.insert(completedSession, at: 0)
        activeSession = nil
        saveState()

        await liveActivity?.end(nil, dismissalPolicy: .immediate)
        liveActivity = nil
    }

    private func restoreSessions() {
        guard let data = UserDefaults.standard.data(forKey: sessionsKey) else { return }
        do {
            sessions = try JSONDecoder().decode([TrackedSession].self, from: data)
        } catch {
            errorMessage = "Saved sessions could not be read: \(error.localizedDescription)"
        }
    }

    private func restoreActiveSession() {
        let activity = activeLiveActivity
        liveActivity = activity

        if let activity {
            activeSession = TrackedSession(
                id: UUID(),
                activity: activity.attributes.activity,
                category: ActivityCategory(rawValue: activity.attributes.category) ?? .other,
                startedAt: activity.attributes.startedAt,
                endedAt: nil
            )
            saveActiveSession()
            return
        }

        guard let data = UserDefaults.standard.data(forKey: activeSessionKey) else { return }
        do {
            activeSession = try JSONDecoder().decode(TrackedSession.self, from: data)
        } catch {
            errorMessage = "The running timer could not be restored: \(error.localizedDescription)"
        }
    }

    private var activeLiveActivity: Activity<TimerActivityAttributes>? {
        Activity<TimerActivityAttributes>.activities.first {
            $0.activityState == .active || $0.activityState == .stale
        }
    }

    private func saveState() {
        do {
            let sessionsData = try JSONEncoder().encode(sessions)
            UserDefaults.standard.set(sessionsData, forKey: sessionsKey)
            saveActiveSession()
        } catch {
            errorMessage = "Timer data could not be saved: \(error.localizedDescription)"
        }
    }

    private func saveActiveSession() {
        guard let activeSession else {
            UserDefaults.standard.removeObject(forKey: activeSessionKey)
            return
        }
        do {
            let data = try JSONEncoder().encode(activeSession)
            UserDefaults.standard.set(data, forKey: activeSessionKey)
        } catch {
            errorMessage = "The running timer could not be saved: \(error.localizedDescription)"
        }
    }
}
