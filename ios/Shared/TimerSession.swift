import Foundation

enum ActivityCategory: String, CaseIterable, Codable, Identifiable {
    case business = "Business"
    case studies = "Studies"
    case personal = "Personal"
    case family = "Family"
    case entertainment = "Entertainment"
    case sleep = "Sleep"

    static let sleepActivityTitle = "Good night 🌙"

    var id: String { rawValue }

    static func orderedNames(from names: [String]) -> [String] {
        let canonicalNames = allCases.map(\.rawValue)
        let normalizedNames = names.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var extraNames: [String] = []
        for name in normalizedNames {
            guard !name.isEmpty,
                  !canonicalNames.contains(where: {
                      $0.caseInsensitiveCompare(name) == .orderedSame
                  }),
                  !extraNames.contains(where: {
                      $0.caseInsensitiveCompare(name) == .orderedSame
                  }) else {
                continue
            }
            extraNames.append(name)
        }
        return canonicalNames + extraNames
    }
}

enum SessionTimerMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case stopwatch
    case timer

    var id: String { rawValue }
}

enum TimerWidgetRoute {
    static func url(for mode: SessionTimerMode) -> URL {
        URL(string: "axiom://timer?mode=\(mode.rawValue)")!
    }

    static func timerMode(from url: URL) -> SessionTimerMode? {
        guard url.scheme == "axiom",
              url.host == "timer",
              let modeValue = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "mode" })?.value else {
            return nil
        }
        return SessionTimerMode(rawValue: modeValue)
    }
}

enum ActivityClassification: String, CaseIterable, Identifiable {
    case productive = "Productive"
    case unproductive = "Unproductive"
    case personal = "Personal"

    var id: String { rawValue }

    static func forCategory(_ category: String) -> ActivityClassification? {
        switch category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "business", "studies":
            return .productive
        case "personal", "family":
            return .personal
        case "entertainment":
            return .unproductive
        case "sleep":
            return nil
        default:
            return .personal
        }
    }
}

enum TimerClockFormatter {
    static func stopwatch(from duration: TimeInterval) -> String {
        let safeDuration = min(max(0, duration.isFinite ? duration : 0), 10_000_000_000)
        let centiseconds = safeDuration * 100
        let totalCentiseconds = Int((centiseconds + centiseconds.ulp).rounded(.down))
        let totalSeconds = totalCentiseconds / 100
        let hundredths = totalCentiseconds % 100
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%02d:%02d:%02d.%02d", hours, minutes, seconds, hundredths)
        }
        return String(format: "%02d:%02d.%02d", minutes, seconds, hundredths)
    }

    static func stopwatchSeconds(from duration: TimeInterval) -> String {
        compactStopwatch(from: duration)
    }

    static func compactStopwatch(from duration: TimeInterval) -> String {
        let safeDuration = min(max(0, duration.isFinite ? duration : 0), 10_000_000_000)
        let totalSeconds = Int(safeDuration.rounded(.down))
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", totalSeconds / 60, seconds)
    }

    static func string(from duration: TimeInterval) -> String {
        let totalSeconds = max(0, Int(duration.rounded(.down)))
        guard totalSeconds > 0 else { return "0s" }

        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%dh %02dm %02ds", hours, minutes, seconds)
        }
        if minutes > 0 {
            return String(format: "%dm %02ds", minutes, seconds)
        }
        return "\(seconds)s"
    }

    static func hoursAndMinutes(from duration: TimeInterval) -> String {
        let safeDuration = min(max(0, duration.isFinite ? duration : 0), 10_000_000_000)
        let totalMinutes = Int(safeDuration / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60

        if hours > 0 {
            return String(format: "%dh %02dm", hours, minutes)
        }
        return "\(minutes)m"
    }

    static func timerCountdown(from duration: TimeInterval) -> String {
        let safeDuration = min(max(0, duration.isFinite ? duration : 0), 10_000_000_000)
        let totalSeconds = Int(safeDuration.rounded(.down))
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", totalSeconds / 60, seconds)
    }

    static func timerDisplay(from remaining: TimeInterval) -> String {
        remaining >= 0
            ? timerCountdown(from: remaining)
            : "+\(timerCountdown(from: -remaining))"
    }

    static func timerRemaining(
        duration: TimeInterval,
        elapsedBeforePause: TimeInterval,
        segmentStartedAt: Date,
        at date: Date
    ) -> TimeInterval {
        duration - elapsedBeforePause - max(0, date.timeIntervalSince(segmentStartedAt))
    }

    static func timerEstimateFireDate(
        duration: TimeInterval,
        elapsedBeforePause: TimeInterval,
        segmentStartedAt: Date,
        now: Date
    ) -> Date? {
        let remaining = duration - elapsedBeforePause
        guard remaining.isFinite, remaining > 0 else { return nil }
        let fireDate = segmentStartedAt.addingTimeInterval(remaining)
        return fireDate > now ? fireDate : nil
    }
}

enum TimerCountdownTimeline {
    static func isEstimateReached(now: Date, endDate: Date) -> Bool {
        now >= endDate
    }

    static func isEstimateReached(elapsed: TimeInterval, duration: TimeInterval) -> Bool {
        elapsed.isFinite && duration.isFinite && duration > 0 && elapsed >= duration
    }

    static func activityStaleDate(isPaused: Bool, countdownEndDate: Date?) -> Date? {
        guard !isPaused else { return nil }
        return countdownEndDate
    }
}

enum TimerDisplayMode {
    case stopwatch
    case countdown

    static func displayMode(
        timerMode: SessionTimerMode,
        estimateSeconds: Int?
    ) -> TimerDisplayMode {
        timerMode == .timer && estimateSeconds != nil ? .countdown : .stopwatch
    }
}

enum TimerTaskEstimate {
    static func latest(from sessions: [TrackedSession]) -> TimeInterval? {
        sessions
            .filter { $0.estimatedDurationSeconds != nil }
            .max { $0.startedAt < $1.startedAt }
            .flatMap { $0.estimatedDurationSeconds.map { TimeInterval($0) } }
    }
}

struct TrackedSession: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let taskID: String
    let activity: String
    let details: String?
    let category: String
    let startedAt: Date
    let timerMode: SessionTimerMode
    let estimatedDurationMinutes: Int?
    let estimatedDurationSeconds: Int?
    let initialEstimatedDurationSeconds: Int?
    var sessionEstimateChangeCount: Int
    var taskEstimateChangeCount: Int
    var endedAt: Date?
    var elapsedBeforePause: TimeInterval
    var lastResumedAt: Date?
    var pausedAt: Date?
    var segments: [TrackedSegment]
    var interruptionOverrideSeconds: Int?
    var actualWorkOverrideSeconds: TimeInterval?
    var interruptionParentSessionID: String?

    var isPaused: Bool { pausedAt != nil }
    var taskIdentifier: String { taskID }
    var activityListTitle: String {
        category.caseInsensitiveCompare(ActivityCategory.sleep.rawValue) == .orderedSame
            ? ActivityCategory.sleepActivityTitle
            : activity
    }
    var duration: TimeInterval { elapsed(at: endedAt ?? Date()) }
    var interruptionDuration: TimeInterval {
        interruption(at: endedAt ?? Date())
    }

    init(
        id: String,
        taskID: String? = nil,
        activity: String,
        details: String? = nil,
        category: String,
        startedAt: Date,
        timerMode: SessionTimerMode = .stopwatch,
        estimatedDurationMinutes: Int? = nil,
        estimatedDurationSeconds: Int? = nil,
        initialEstimatedDurationSeconds: Int? = nil,
        sessionEstimateChangeCount: Int = 0,
        taskEstimateChangeCount: Int = 0,
        endedAt: Date? = nil,
        elapsedBeforePause: TimeInterval = 0,
        lastResumedAt: Date? = nil,
        pausedAt: Date? = nil,
        segments: [TrackedSegment] = [],
        interruptionOverrideSeconds: Int? = nil,
        actualWorkOverrideSeconds: TimeInterval? = nil,
        interruptionParentSessionID: String? = nil
    ) {
        self.id = id
        self.taskID = taskID ?? id
        self.activity = activity
        self.details = details
        self.category = category
        self.startedAt = startedAt
        self.timerMode = timerMode
        let currentEstimate = estimatedDurationSeconds ??
            estimatedDurationMinutes.map { $0 * 60 }
        self.estimatedDurationSeconds = currentEstimate
        self.estimatedDurationMinutes = estimatedDurationMinutes ??
            estimatedDurationSeconds.map { $0 / 60 }
        let normalizedEstimateChangeCount = max(0, sessionEstimateChangeCount)
        self.initialEstimatedDurationSeconds = initialEstimatedDurationSeconds ??
            (normalizedEstimateChangeCount == 0 ? currentEstimate : nil)
        self.sessionEstimateChangeCount = normalizedEstimateChangeCount
        self.taskEstimateChangeCount = max(0, taskEstimateChangeCount)
        self.endedAt = endedAt
        self.elapsedBeforePause = elapsedBeforePause
        self.lastResumedAt = lastResumedAt
        self.pausedAt = pausedAt
        self.segments = segments
        self.interruptionOverrideSeconds = interruptionOverrideSeconds
        self.actualWorkOverrideSeconds = actualWorkOverrideSeconds
        self.interruptionParentSessionID = interruptionParentSessionID
    }

    func elapsed(at date: Date) -> TimeInterval {
        if let interruptionOverrideSeconds, endedAt != nil {
            return max(0, actualWorkOverrideSeconds ??
                (totalElapsed(at: date) - TimeInterval(max(0, interruptionOverrideSeconds))))
        }
        if !segments.isEmpty {
            return segments.reduce(0) { total, segment in
                let end = segment.endedAt ?? date
                return total + max(0, end.timeIntervalSince(segment.startedAt))
            }
        }
        guard pausedAt == nil else { return max(0, elapsedBeforePause) }
        let segmentStart = lastResumedAt ?? startedAt
        return max(0, elapsedBeforePause + (date.timeIntervalSince(segmentStart)))
    }

    func totalElapsed(at date: Date) -> TimeInterval {
        max(0, (endedAt ?? date).timeIntervalSince(startedAt))
    }

    func interruption(at date: Date) -> TimeInterval {
        if let interruptionOverrideSeconds, endedAt != nil {
            return min(
                totalElapsed(at: date),
                TimeInterval(max(0, interruptionOverrideSeconds))
            )
        }
        return max(0, totalElapsed(at: date) - elapsed(at: date))
    }

    func interruption(at date: Date, excluding sessions: [TrackedSession]) -> TimeInterval {
        let totalInterruption = interruption(at: date)
        if interruptionOverrideSeconds != nil, endedAt != nil {
            return totalInterruption
        }
        guard totalInterruption > 0, !segments.isEmpty else {
            return totalInterruption
        }

        return max(0, totalInterruption - otherActivityDuringPauses(
            at: date,
            excluding: sessions
        ))
    }

    func pausedIntervals(at date: Date) -> [DateInterval] {
        guard !segments.isEmpty else { return [] }

        let sessionEnd = min(endedAt ?? date, date)
        var cursor = startedAt
        var intervals: [DateInterval] = []
        let workIntervals = segments.compactMap { segment -> DateInterval? in
            let end = min(segment.endedAt ?? (isPaused ? segment.startedAt : date), sessionEnd)
            guard end > segment.startedAt else { return nil }
            return DateInterval(start: segment.startedAt, end: end)
        }
        .sorted { $0.start < $1.start }

        for interval in workIntervals {
            let start = max(startedAt, interval.start)
            let end = min(sessionEnd, interval.end)
            if start > cursor {
                intervals.append(DateInterval(start: cursor, end: start))
            }
            cursor = max(cursor, end)
        }
        if cursor < sessionEnd {
            intervals.append(DateInterval(start: cursor, end: sessionEnd))
        }
        return intervals
    }

    func otherActivityDuringPauses(
        at date: Date,
        excluding sessions: [TrackedSession]
    ) -> TimeInterval {
        let pausedIntervals = pausedIntervals(at: date)
        guard !pausedIntervals.isEmpty else { return 0 }

        let otherWorkIntervals = sessions
            .filter {
                $0.id != id &&
                    $0.interruptionParentSessionID != id
            }
            .flatMap { session -> [DateInterval] in
                let sessionIntervals: [DateInterval]
                if session.segments.isEmpty {
                    guard !session.isPaused else { return [] }
                    let end = min(session.endedAt ?? date, date)
                    sessionIntervals = end > session.startedAt
                        ? [DateInterval(start: session.startedAt, end: end)]
                        : []
                } else {
                    sessionIntervals = session.segments.compactMap { segment in
                        let end = min(
                            segment.endedAt ?? (session.isPaused ? segment.startedAt : date),
                            date
                        )
                        guard end > segment.startedAt else { return nil }
                        return DateInterval(start: segment.startedAt, end: end)
                    }
                }
                return sessionIntervals
            }

        return pausedIntervals.reduce(0.0) { total, pause in
            let overlaps = otherWorkIntervals.compactMap { interval -> DateInterval? in
                let start = max(pause.start, interval.start)
                let end = min(pause.end, interval.end)
                return end > start ? DateInterval(start: start, end: end) : nil
            }
            return total + Self.combinedDuration(of: overlaps)
        }
    }

    private static func combinedDuration(of intervals: [DateInterval]) -> TimeInterval {
        let sorted = intervals.sorted { $0.start < $1.start }
        guard var current = sorted.first else { return 0 }
        var total: TimeInterval = 0
        for interval in sorted.dropFirst() {
            if interval.start <= current.end {
                current = DateInterval(start: current.start, end: max(current.end, interval.end))
            } else {
                total += current.duration
                current = interval
            }
        }
        return total + current.duration
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case taskID
        case activity
        case details
        case category
        case startedAt
        case timerMode
        case estimatedDurationMinutes
        case estimatedDurationSeconds
        case initialEstimatedDurationSeconds
        case sessionEstimateChangeCount
        case taskEstimateChangeCount
        case endedAt
        case elapsedBeforePause
        case lastResumedAt
        case pausedAt
        case segments
        case interruptionOverrideSeconds
        case actualWorkOverrideSeconds
        case interruptionParentSessionID
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        taskID = try values.decodeIfPresent(String.self, forKey: .taskID) ?? id
        activity = try values.decode(String.self, forKey: .activity)
        details = try values.decodeIfPresent(String.self, forKey: .details)
        category = try values.decode(String.self, forKey: .category)
        startedAt = try values.decode(Date.self, forKey: .startedAt)
        timerMode = try values.decodeIfPresent(SessionTimerMode.self, forKey: .timerMode) ?? .stopwatch
        let legacyMinutes = try values.decodeIfPresent(Int.self, forKey: .estimatedDurationMinutes)
        let preciseSeconds = try values.decodeIfPresent(Int.self, forKey: .estimatedDurationSeconds)
        let currentEstimate = preciseSeconds ?? legacyMinutes.map { $0 * 60 }
        estimatedDurationSeconds = currentEstimate
        estimatedDurationMinutes = legacyMinutes ?? preciseSeconds.map { $0 / 60 }
        let decodedEstimateChangeCount = max(
            0,
            try values.decodeIfPresent(Int.self, forKey: .sessionEstimateChangeCount) ?? 0
        )
        sessionEstimateChangeCount = decodedEstimateChangeCount
        initialEstimatedDurationSeconds = try values.decodeIfPresent(
            Int.self,
            forKey: .initialEstimatedDurationSeconds
        ) ?? (decodedEstimateChangeCount == 0 ? currentEstimate : nil)
        taskEstimateChangeCount = max(
            0,
            try values.decodeIfPresent(Int.self, forKey: .taskEstimateChangeCount) ?? 0
        )
        endedAt = try values.decodeIfPresent(Date.self, forKey: .endedAt)
        elapsedBeforePause = try values.decodeIfPresent(TimeInterval.self, forKey: .elapsedBeforePause) ?? 0
        lastResumedAt = try values.decodeIfPresent(Date.self, forKey: .lastResumedAt)
        pausedAt = try values.decodeIfPresent(Date.self, forKey: .pausedAt)
        segments = try values.decodeIfPresent([TrackedSegment].self, forKey: .segments) ?? []
        interruptionOverrideSeconds = try values.decodeIfPresent(
            Int.self,
            forKey: .interruptionOverrideSeconds
        )
        actualWorkOverrideSeconds = try values.decodeIfPresent(
            TimeInterval.self,
            forKey: .actualWorkOverrideSeconds
        )
        interruptionParentSessionID = try values.decodeIfPresent(
            String.self,
            forKey: .interruptionParentSessionID
        )
    }
}

enum SessionDisplayOrder {
    static func shouldDisplayTaskMetrics(sessionCount: Int) -> Bool {
        sessionCount > 1
    }

    static func chronologicalNumbers(in sessions: [TrackedSession]) -> [String: Int] {
        let chronologicalSessions = sessions.sorted {
            if $0.startedAt == $1.startedAt {
                return $0.id < $1.id
            }
            return $0.startedAt < $1.startedAt
        }
        return Dictionary(uniqueKeysWithValues: chronologicalSessions.enumerated().map {
            ($0.element.id, $0.offset + 1)
        })
    }

    static func prioritizing(
        _ selectedSessionID: String,
        among sessions: [TrackedSession]
    ) -> [TrackedSession] {
        let chronologicalSessions = sessions.sorted {
            if $0.startedAt == $1.startedAt {
                return $0.id < $1.id
            }
            return $0.startedAt > $1.startedAt
        }
        guard let selectedSession = chronologicalSessions.first(where: {
            $0.id == selectedSessionID
        }) else {
            return chronologicalSessions
        }
        return [selectedSession] + chronologicalSessions.filter {
            $0.id != selectedSessionID
        }
    }
}

struct MorningRoutineSummary {
    let wakeUp: Date
    let firstActivityAt: Date?

    var duration: TimeInterval? {
        firstActivityAt.map { max(0, $0.timeIntervalSince(wakeUp)) }
    }
}

enum MorningRoutineResolver {
    static func resolve(
        after wakeUp: Date,
        sessions: [TrackedSession],
        now: Date
    ) -> MorningRoutineSummary {
        let firstActivityAt = sessions
            .filter { session in
                let category = session.category.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !category.isEmpty,
                      category.caseInsensitiveCompare("Sleep") != .orderedSame,
                      category.caseInsensitiveCompare("Entertainment") != .orderedSame else {
                    return false
                }
                return true
            }
            .flatMap { session -> [Date] in
                let intervals: [DateInterval]
                if session.segments.isEmpty {
                    let end = session.endedAt ?? (session.isPaused ? session.pausedAt : now)
                    intervals = end.map { $0 > session.startedAt
                        ? [DateInterval(start: session.startedAt, end: $0)]
                        : [] } ?? []
                } else {
                    intervals = session.segments.compactMap { segment in
                        let end = segment.endedAt ?? (session.isPaused ? nil : now)
                        guard let end, end > segment.startedAt else { return nil }
                        return DateInterval(start: segment.startedAt, end: end)
                    }
                }
                return intervals.compactMap { interval in
                    let activityAt = max(wakeUp, interval.start)
                    guard activityAt < interval.end, activityAt <= now else { return nil }
                    return activityAt
                }
            }
            .min()

        return MorningRoutineSummary(wakeUp: wakeUp, firstActivityAt: firstActivityAt)
    }
}

enum SleepIntervalResolver {
    static func validInterval(start: Date?, end: Date?) -> DateInterval? {
        guard let start, let end else { return nil }
        let duration = end.timeIntervalSince(start)
        guard duration > 0, duration <= 24 * 60 * 60 else { return nil }
        return DateInterval(start: start, end: end)
    }
}

struct TrackedSegment: Codable, Equatable, Sendable {
    let startedAt: Date
    var endedAt: Date?
}

enum TimerSyncActionType: String, Codable {
    case start
    case pause
    case resume
    case stop
    case updateEstimate
    case updateInterruption
}

struct TimerSyncAction: Codable, Identifiable {
    let id: String
    let type: TimerSyncActionType
    let sessionID: String
    let timestamp: Date
    var estimatedDurationSeconds: Int? = nil
    var interruptionSeconds: Int? = nil
    var sessionSnapshot: TrackedSession? = nil
}

struct SessionIntervalDeletion: Codable, Identifiable, Equatable {
    let sessionID: String
    let start: Date
    let end: Date

    var id: String {
        "\(sessionID)-\(Int64(start.timeIntervalSince1970 * 1000))-\(Int64(end.timeIntervalSince1970 * 1000))"
    }
}

struct PendingDeletionRequest: Codable, Identifiable, Equatable {
    let id: String
    let sessionID: String
    let interval: SessionIntervalDeletion?
    var executeAfter: Date
    var attemptCount: Int

    static func session(_ sessionID: String, executeAfter: Date) -> PendingDeletionRequest {
        PendingDeletionRequest(
            id: UUID().uuidString,
            sessionID: sessionID,
            interval: nil,
            executeAfter: executeAfter,
            attemptCount: 0
        )
    }

    static func forInterval(
        _ interval: SessionIntervalDeletion,
        executeAfter: Date
    ) -> PendingDeletionRequest {
        PendingDeletionRequest(
            id: UUID().uuidString,
            sessionID: interval.sessionID,
            interval: interval,
            executeAfter: executeAfter,
            attemptCount: 0
        )
    }
}

struct PendingRecentlyDeletedDeletionRequest: Codable, Identifiable, Equatable {
    let id: String
    let sessionIDs: Set<String>
    var executeAfter: Date
    var attemptCount: Int

    static func sessions(
        _ sessionIDs: Set<String>,
        executeAfter: Date
    ) -> PendingRecentlyDeletedDeletionRequest {
        PendingRecentlyDeletedDeletionRequest(
            id: UUID().uuidString,
            sessionIDs: sessionIDs,
            executeAfter: executeAfter,
            attemptCount: 0
        )
    }
}

struct PendingRecentlyDeletedRestoreRequest: Codable, Identifiable, Equatable {
    let id: String
    let sessionIDs: Set<String>
    let optimisticallyAddedSessionIDs: Set<String>
    let undoDeadline: Date
    var executeAfter: Date
    var attemptCount: Int

    static func sessions(
        _ sessionIDs: Set<String>,
        optimisticallyAddedSessionIDs: Set<String>,
        undoDeadline: Date
    ) -> PendingRecentlyDeletedRestoreRequest {
        PendingRecentlyDeletedRestoreRequest(
            id: UUID().uuidString,
            sessionIDs: sessionIDs,
            optimisticallyAddedSessionIDs: optimisticallyAddedSessionIDs,
            undoDeadline: undoDeadline,
            executeAfter: undoDeadline,
            attemptCount: 0
        )
    }
}

enum TimerPersistenceError: LocalizedError {
    case invalidSessions(String)
    case invalidActiveSession(String)
    case invalidPendingActions(String)
    case invalidPendingDeletions(String)
    case invalidPendingRecentlyDeletedDeletions(String)
    case invalidPendingRecentlyDeletedRestores(String)
    case activeSessionNotFound

    var errorDescription: String? {
        switch self {
        case .invalidSessions(let reason):
            return "Saved sessions could not be read: \(reason)"
        case .invalidActiveSession(let reason):
            return "The running timer could not be read: \(reason)"
        case .invalidPendingActions(let reason):
            return "Pending timer changes could not be read: \(reason)"
        case .invalidPendingDeletions(let reason):
            return "Pending deletions could not be read: \(reason)"
        case .invalidPendingRecentlyDeletedDeletions(let reason):
            return "Pending Recently Deleted changes could not be read: \(reason)"
        case .invalidPendingRecentlyDeletedRestores(let reason):
            return "Pending Recently Deleted restores could not be read: \(reason)"
        case .activeSessionNotFound:
            return "The running timer could not be found. Open the app and check its timer."
        }
    }
}

enum TimerPersistence {
    static let sessionsKey = "trackedSessions"
    static let activeSessionKey = "activeTrackedSession"
    static let pendingActionsKey = "pendingTimerActions"
    static let pendingDeletionsKey = "pendingSessionDeletions"
    static let pendingRecentlyDeletedDeletionsKey = "pendingRecentlyDeletedDeletions"
    static let pendingRecentlyDeletedRestoresKey = "pendingRecentlyDeletedRestores"
    static let syncRevisionKey = "timerSyncRevision"
    static let sessionHistoryOffsetKey = "timerSessionHistoryOffset"

    static func loadSyncRevision() -> Int? {
        guard let revision = UserDefaults.standard.object(forKey: syncRevisionKey) as? Int,
              revision >= 0 else {
            return nil
        }
        return revision
    }

    static func saveSyncRevision(_ revision: Int) {
        guard revision >= 0 else { return }
        UserDefaults.standard.set(revision, forKey: syncRevisionKey)
    }

    static func loadSessionHistoryOffset() -> Int? {
        guard let offset = UserDefaults.standard.object(
            forKey: sessionHistoryOffsetKey
        ) as? Int, offset >= 0 else {
            return nil
        }
        return offset
    }

    static func saveSessionHistoryOffset(_ offset: Int?) {
        guard let offset, offset >= 0 else {
            UserDefaults.standard.removeObject(forKey: sessionHistoryOffsetKey)
            return
        }
        UserDefaults.standard.set(offset, forKey: sessionHistoryOffsetKey)
    }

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

    static func loadPendingActions() throws -> [TimerSyncAction] {
        guard let data = UserDefaults.standard.data(forKey: pendingActionsKey) else { return [] }
        do {
            return try JSONDecoder().decode([TimerSyncAction].self, from: data)
        } catch {
            throw TimerPersistenceError.invalidPendingActions(error.localizedDescription)
        }
    }

    static func enqueue(_ action: TimerSyncAction) throws {
        var actions = try loadPendingActions()
        actions.append(action)
        UserDefaults.standard.set(try JSONEncoder().encode(actions), forKey: pendingActionsKey)
    }

    static func removePendingAction(id: String) throws {
        let actions = try loadPendingActions().filter { $0.id != id }
        UserDefaults.standard.set(try JSONEncoder().encode(actions), forKey: pendingActionsKey)
    }

    static func loadPendingDeletions() throws -> [PendingDeletionRequest] {
        guard let data = UserDefaults.standard.data(forKey: pendingDeletionsKey) else { return [] }
        do {
            return try JSONDecoder().decode([PendingDeletionRequest].self, from: data)
        } catch {
            throw TimerPersistenceError.invalidPendingDeletions(error.localizedDescription)
        }
    }

    static func savePendingDeletions(_ requests: [PendingDeletionRequest]) throws {
        UserDefaults.standard.set(try JSONEncoder().encode(requests), forKey: pendingDeletionsKey)
    }

    static func loadPendingRecentlyDeletedDeletions() throws
        -> [PendingRecentlyDeletedDeletionRequest] {
        guard let data = UserDefaults.standard.data(
            forKey: pendingRecentlyDeletedDeletionsKey
        ) else { return [] }
        do {
            return try JSONDecoder().decode(
                [PendingRecentlyDeletedDeletionRequest].self,
                from: data
            )
        } catch {
            throw TimerPersistenceError.invalidPendingRecentlyDeletedDeletions(
                error.localizedDescription
            )
        }
    }

    static func savePendingDeletionState(
        _ requests: [PendingDeletionRequest],
        recentlyDeletedRequests: [PendingRecentlyDeletedDeletionRequest]
    ) throws {
        let deletionData = try JSONEncoder().encode(requests)
        let recentlyDeletedData = try JSONEncoder().encode(recentlyDeletedRequests)
        UserDefaults.standard.set(deletionData, forKey: pendingDeletionsKey)
        UserDefaults.standard.set(
            recentlyDeletedData,
            forKey: pendingRecentlyDeletedDeletionsKey
        )
    }

    static func savePendingRecentlyDeletedDeletions(
        _ requests: [PendingRecentlyDeletedDeletionRequest]
    ) throws {
        UserDefaults.standard.set(
            try JSONEncoder().encode(requests),
            forKey: pendingRecentlyDeletedDeletionsKey
        )
    }

    static func loadPendingRecentlyDeletedRestores() throws
        -> [PendingRecentlyDeletedRestoreRequest] {
        guard let data = UserDefaults.standard.data(
            forKey: pendingRecentlyDeletedRestoresKey
        ) else { return [] }
        do {
            return try JSONDecoder().decode(
                [PendingRecentlyDeletedRestoreRequest].self,
                from: data
            )
        } catch {
            throw TimerPersistenceError.invalidPendingRecentlyDeletedRestores(
                error.localizedDescription
            )
        }
    }

    static func savePendingRecentlyDeletedRestores(
        _ requests: [PendingRecentlyDeletedRestoreRequest]
    ) throws {
        UserDefaults.standard.set(
            try JSONEncoder().encode(requests),
            forKey: pendingRecentlyDeletedRestoresKey
        )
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
        guard var session = try loadActiveSession(),
              UUID(uuidString: session.id) == id else {
            throw TimerPersistenceError.activeSessionNotFound
        }

        if let openSegmentIndex = session.segments.lastIndex(where: { $0.endedAt == nil }) {
            session.segments[openSegmentIndex].endedAt = date
        }
        session.elapsedBeforePause = session.elapsed(at: date)
        session.endedAt = date
        var sessions = try loadSessions()
        sessions.removeAll { $0.id == session.id }
        sessions.insert(session, at: 0)
        let sessionsData = try JSONEncoder().encode(sessions)
        UserDefaults.standard.set(sessionsData, forKey: sessionsKey)
        UserDefaults.standard.removeObject(forKey: activeSessionKey)
        try enqueue(TimerSyncAction(
            id: UUID().uuidString,
            type: .stop,
            sessionID: session.id,
            timestamp: date
        ))
        return session
    }
}
