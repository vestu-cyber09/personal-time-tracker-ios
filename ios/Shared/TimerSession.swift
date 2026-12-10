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
    var elapsedBeforePause: TimeInterval
    var lastResumedAt: Date?
    var pausedAt: Date?

    var isPaused: Bool { pausedAt != nil }
    var duration: TimeInterval { elapsed(at: endedAt ?? Date()) }

    init(
        id: UUID,
        activity: String,
        category: ActivityCategory,
        startedAt: Date,
        endedAt: Date? = nil,
        elapsedBeforePause: TimeInterval = 0,
        lastResumedAt: Date? = nil,
        pausedAt: Date? = nil
    ) {
        self.id = id
        self.activity = activity
        self.category = category
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.elapsedBeforePause = elapsedBeforePause
        self.lastResumedAt = lastResumedAt
        self.pausedAt = pausedAt
    }

    func elapsed(at date: Date) -> TimeInterval {
        guard pausedAt == nil else { return max(0, elapsedBeforePause) }
        let segmentStart = lastResumedAt ?? startedAt
        return max(0, elapsedBeforePause + (date.timeIntervalSince(segmentStart)))
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case activity
        case category
        case startedAt
        case endedAt
        case elapsedBeforePause
        case lastResumedAt
        case pausedAt
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        activity = try values.decode(String.self, forKey: .activity)
        category = try values.decode(ActivityCategory.self, forKey: .category)
        startedAt = try values.decode(Date.self, forKey: .startedAt)
        endedAt = try values.decodeIfPresent(Date.self, forKey: .endedAt)
        elapsedBeforePause = try values.decodeIfPresent(TimeInterval.self, forKey: .elapsedBeforePause) ?? 0
        lastResumedAt = try values.decodeIfPresent(Date.self, forKey: .lastResumedAt)
        pausedAt = try values.decodeIfPresent(Date.self, forKey: .pausedAt)
    }
}

enum TimerPersistenceError: LocalizedError {
    case invalidSessions(String)
    case invalidActiveSession(String)
    case activeSessionNotFound

    var errorDescription: String? {
        switch self {
        case .invalidSessions(let reason):
            return "Saved sessions could not be read: \(reason)"
        case .invalidActiveSession(let reason):
            return "The running timer could not be read: \(reason)"
        case .activeSessionNotFound:
            return "The running timer could not be found. Open the app and check its timer."
        }
    }
}

enum TimerPersistence {
    static let sessionsKey = "trackedSessions"
    static let activeSessionKey = "activeTrackedSession"

    static func loadSessions() throws -> [TrackedSession] {
        guard let data = UserDefaults.standard.data(forKey: sessionsKey) else { return [] }
        do {
            return try JSONDecoder().decode([TrackedSession].self, from: data)
        } catch {
            throw TimerPersistenceError.invalidSessions(error.localizedDescription)
        }
    }

    static func loadActiveSession() throws -> TrackedSession? {
        guard let data = UserDefaults.standard.data(forKey: activeSessionKey) else { return nil }
        do {
            return try JSONDecoder().decode(TrackedSession.self, from: data)
        } catch {
            throw TimerPersistenceError.invalidActiveSession(error.localizedDescription)
        }
    }

    static func encodeActiveSession(_ session: TrackedSession) throws -> Data {
        try JSONEncoder().encode(session)
    }

    static func saveActiveSession(_ session: TrackedSession) throws {
        UserDefaults.standard.set(try encodeActiveSession(session), forKey: activeSessionKey)
    }

    static func save(sessions: [TrackedSession], activeSession: TrackedSession?) throws {
        let sessionsData = try JSONEncoder().encode(sessions)
        let activeData = try activeSession.map { try encodeActiveSession($0) }
        UserDefaults.standard.set(sessionsData, forKey: sessionsKey)
        if let activeData {
            UserDefaults.standard.set(activeData, forKey: activeSessionKey)
        } else {
            UserDefaults.standard.removeObject(forKey: activeSessionKey)
        }
    }

    static func completeActiveSession(id: UUID, at date: Date) throws -> TrackedSession {
        guard var session = try loadActiveSession(), session.id == id else {
            throw TimerPersistenceError.activeSessionNotFound
        }

        session.endedAt = date
        var sessions = try loadSessions()
        sessions.insert(session, at: 0)
        let sessionsData = try JSONEncoder().encode(sessions)
        UserDefaults.standard.set(sessionsData, forKey: sessionsKey)
        UserDefaults.standard.removeObject(forKey: activeSessionKey)
        return session
    }
}
