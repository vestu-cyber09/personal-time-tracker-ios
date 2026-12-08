import ActivityKit
import Combine
import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published var activityDescription = ""
    @Published var selectedCategory = "Business"
    @Published private(set) var activeSession: PersistedSession?
    @Published var errorMessage: String?

    let categories = ["Business", "Studies", "Entertainment", "Personal", "Sleep", "Family"]

    private let persistenceKey = "activeTimeTrackingSession"
    private var liveActivity: Activity<TimeTrackingAttributes>?

    init() {
        if let data = UserDefaults.standard.data(forKey: persistenceKey) {
            do {
                let session = try JSONDecoder().decode(PersistedSession.self, from: data)
                activeSession = session
                liveActivity = Activity<TimeTrackingAttributes>.activities.first {
                    $0.id == session.activityID
                }
                return
            } catch {
                errorMessage = "Saved timer details could not be restored: \(error.localizedDescription)"
            }
        }

        guard let activity = Activity<TimeTrackingAttributes>.activities.first else { return }
        let session = PersistedSession(
            trackingID: activity.attributes.trackingID,
            activityDescription: activity.attributes.activityDescription,
            category: activity.attributes.category,
            startedAt: activity.contentState.startedAt,
            activityID: activity.id
        )
        activeSession = session
        liveActivity = activity
        do {
            try save(session)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func start() async throws {
        guard activeSession == nil else {
            throw TrackerError.sessionAlreadyRunning
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            throw TrackerError.liveActivitiesDisabled
        }

        let description = activityDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !description.isEmpty else {
            throw TrackerError.activityDescriptionRequired
        }

        let session = PersistedSession(
            trackingID: UUID().uuidString,
            activityDescription: description,
            category: selectedCategory,
            startedAt: Date(),
            activityID: nil
        )
        try save(session)
        activeSession = session

        var requestedActivity: Activity<TimeTrackingAttributes>?
        do {
            let attributes = TimeTrackingAttributes(
                trackingID: session.trackingID,
                activityDescription: session.activityDescription,
                category: session.category
            )
            let state = TimeTrackingAttributes.ContentState(startedAt: session.startedAt)
            let activity = try Activity.request(
                attributes: attributes,
                contentState: state,
                pushType: nil
            )
            requestedActivity = activity
            var savedSession = session
            savedSession.activityID = activity.id
            try save(savedSession)
            activeSession = savedSession
            liveActivity = activity
        } catch {
            if let requestedActivity {
                await requestedActivity.end(
                    using: TimeTrackingAttributes.ContentState(startedAt: session.startedAt),
                    dismissalPolicy: .immediate
                )
            }
            activeSession = nil
            UserDefaults.standard.removeObject(forKey: persistenceKey)
            throw error
        }
    }

    func stop() async {
        guard let session = activeSession else { return }

        let activity = liveActivity ?? Activity<TimeTrackingAttributes>.activities.first {
            $0.attributes.trackingID == session.trackingID
        }
        if let activity {
            await activity.end(
                using: TimeTrackingAttributes.ContentState(startedAt: session.startedAt),
                dismissalPolicy: .immediate
            )
        }

        activeSession = nil
        liveActivity = nil
        UserDefaults.standard.removeObject(forKey: persistenceKey)
    }

    func restoreActivityIfNeeded() async {
        guard let session = activeSession, liveActivity == nil else { return }

        if let existingActivity = Activity<TimeTrackingAttributes>.activities.first(where: {
            $0.attributes.trackingID == session.trackingID
        }) {
            liveActivity = existingActivity
            if session.activityID != existingActivity.id {
                var updatedSession = session
                updatedSession.activityID = existingActivity.id
                do {
                    try save(updatedSession)
                    activeSession = updatedSession
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = TrackerError.liveActivitiesDisabled.localizedDescription
            return
        }

        var requestedActivity: Activity<TimeTrackingAttributes>?
        do {
            let attributes = TimeTrackingAttributes(
                trackingID: session.trackingID,
                activityDescription: session.activityDescription,
                category: session.category
            )
            let activity = try Activity.request(
                attributes: attributes,
                contentState: TimeTrackingAttributes.ContentState(startedAt: session.startedAt),
                pushType: nil
            )
            requestedActivity = activity
            var updatedSession = session
            updatedSession.activityID = activity.id
            try save(updatedSession)
            activeSession = updatedSession
            liveActivity = activity
        } catch {
            if let requestedActivity {
                await requestedActivity.end(
                    using: TimeTrackingAttributes.ContentState(startedAt: session.startedAt),
                    dismissalPolicy: .immediate
                )
            }
            errorMessage = error.localizedDescription
        }
    }

    private func save(_ session: PersistedSession) throws {
        let data = try JSONEncoder().encode(session)
        UserDefaults.standard.set(data, forKey: persistenceKey)
    }
}

struct PersistedSession: Codable, Equatable {
    let trackingID: String
    let activityDescription: String
    let category: String
    let startedAt: Date
    var activityID: String?
}

private enum TrackerError: LocalizedError {
    case sessionAlreadyRunning
    case liveActivitiesDisabled
    case activityDescriptionRequired

    var errorDescription: String? {
        switch self {
        case .sessionAlreadyRunning:
            return "A timer is already running."
        case .liveActivitiesDisabled:
            return "Live Activities are turned off for this iPhone. Enable them in Settings to start a Dynamic Island timer."
        case .activityDescriptionRequired:
            return "Enter an activity before starting the timer."
        }
    }
}
