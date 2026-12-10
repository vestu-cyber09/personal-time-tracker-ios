import ActivityKit
import Combine
import Foundation

@MainActor
final class TimerStore: ObservableObject {
    @Published private(set) var sessions: [TrackedSession] = []
    @Published private(set) var activeSession: TrackedSession?
    @Published var errorMessage: String?

    private var liveActivity: Activity<TimerActivityAttributes>?

    init() {
        refreshFromPersistence()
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
            startedAt: startDate,
            sessionID: session.id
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
                content: ActivityContent(
                    state: TimerActivityAttributes.ContentState(segmentStartedAt: startDate),
                    staleDate: nil
                ),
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

        do {
            let completedSession = try await TimerActivityController.stop(
                sessionID: session.id,
                activity: liveActivity
            )
            sessions.insert(completedSession, at: 0)
            activeSession = nil
            liveActivity = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func togglePause() async {
        guard let session = activeSession else {
            errorMessage = "There is no running timer to pause or resume."
            return
        }

        do {
            activeSession = try await TimerActivityController.togglePause(
                sessionID: session.id,
                activity: liveActivity
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshFromPersistence() {
        do {
            sessions = try TimerPersistence.loadSessions()
            let savedSession = try TimerPersistence.loadActiveSession()

            guard let activity = activeLiveActivity else {
                liveActivity = nil
                activeSession = savedSession
                return
            }

            liveActivity = activity
            if let savedSession,
               activity.attributes.sessionID == nil || activity.attributes.sessionID == savedSession.id {
                activeSession = savedSession
                return
            }

            let state = activity.content.state
            let reconstructedSession = TrackedSession(
                id: activity.attributes.sessionID ?? UUID(),
                activity: activity.attributes.activity,
                category: ActivityCategory(rawValue: activity.attributes.category) ?? .other,
                startedAt: activity.attributes.startedAt,
                elapsedBeforePause: state.elapsedBeforePause,
                lastResumedAt: state.isPaused ? nil : (state.segmentStartedAt ?? activity.attributes.startedAt),
                pausedAt: state.isPaused ? Date() : nil
            )
            activeSession = reconstructedSession
            try TimerPersistence.saveActiveSession(reconstructedSession)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var activeLiveActivity: Activity<TimerActivityAttributes>? {
        Activity<TimerActivityAttributes>.activities.first {
            $0.activityState == .active || $0.activityState == .stale
        }
    }

    private func saveState() {
        do {
            try TimerPersistence.save(sessions: sessions, activeSession: activeSession)
        } catch {
            errorMessage = "Timer data could not be saved: \(error.localizedDescription)"
        }
    }
}
