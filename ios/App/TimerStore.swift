import ActivityKit
import Combine
import Foundation
import GoogleSignIn
import UIKit

struct SessionContinuationRequest: Identifiable {
    let id = UUID()
    let session: TrackedSession
    let sourceGeometryID: String
}

@MainActor
final class TimerStore: ObservableObject {
    @Published private(set) var sessions: [TrackedSession] = []
    @Published private(set) var pendingSessionDeletionIDs = Set<String>()
    @Published private(set) var pendingIntervalDeletionKeys = Set<String>()
    @Published private(set) var pendingRecentlyDeletedSessionDeletionIDs = Set<String>()
    @Published private(set) var undoableSessionDeletionIDs = Set<String>()
    @Published private(set) var undoableIntervalDeletionIDs = Set<String>()
    @Published private(set) var undoableRecentlyDeletedSessionDeletionIDs = Set<String>()
    @Published private(set) var isSessionDeletionUndoAvailable = false
    @Published private(set) var isCommittingSessionDeletion = false
    @Published private(set) var pendingDeletionCount = 0
    @Published private(set) var isDeletionStatusDismissed = false
    @Published private(set) var activeSession: TrackedSession? {
        didSet {
            if let activeSession {
                startEstimateAlertMonitor(for: activeSession)
            } else {
                estimateAlertMonitorTask?.cancel()
                estimateAlertMonitorTask = nil
            }
            synchronizeLiveActivityStopwatchRefresh()
        }
    }
    @Published private(set) var categories = ActivityCategory.allCases.map(\.rawValue)
    @Published private(set) var sleepRecords: [CloudSleepRecord] = []
    @Published private(set) var recentlyDeletedSessions: [TrackedSession] = []
    @Published private(set) var recentlyDeletedAtBySessionID: [String: Date] = [:]
    @Published private(set) var recentlyDeletedTotalCount = 0
    @Published private(set) var recentlyDeletedLoadError: String?
    @Published private(set) var isLoadingRecentlyDeleted = false
    @Published private(set) var recentlyDeletedNextOffset: Int?
    @Published private(set) var isLoadingSessionHistory = false
    @Published private(set) var sessionHistoryLoadError: String?
    @Published private(set) var sessionHistoryNextOffset: Int? =
        TimerPersistence.loadSessionHistoryOffset()
    @Published private(set) var isLoadingSleepHistory = false
    @Published private(set) var sleepHistoryLoadError: String?
    @Published private(set) var sleepHistoryNextOffset: Int?
    @Published private(set) var isRestoringRecentlyDeleted = false
    @Published private(set) var restoreStatusCount = 0
    @Published private(set) var restoreUndoSessionIDs = Set<String>()
    @Published private(set) var restoreUndoDeadline: Date?
    @Published private(set) var isRestoreStatusDismissed = false
    @Published private(set) var pendingSessionContinuationRequest: SessionContinuationRequest?
    @Published private(set) var productiveCategories = ["Business", "Studies"]
    @Published private(set) var unproductiveCategories = ["Entertainment"]
    @Published private(set) var personalCategories = ["Personal", "Family", "Other"]
    @Published private(set) var accountEmail: String?
    @Published private(set) var syncMessage = "Sign in with Google to sync your sessions."
    @Published var errorMessage: String?

    private let syncClient = GoogleAppsScriptClient(
        endpointURLString: GoogleOAuthConfiguration.appsScriptURL
    )
    private var googleUser: GIDGoogleUser?
    private var liveActivity: Activity<TimerActivityAttributes>?
    private var isSyncing = false
    private var syncRequestedWhileSyncing = false
    private var syncCompletionWaiters: [CheckedContinuation<Void, Never>] = []
    private var isActiveDurationSyncing = false
    private var isAppForeground = false
    private var foregroundSyncTask: Task<Void, Never>?
    private var foregroundSyncGeneration = UUID()
    private var lastForegroundSyncAt = Date.distantPast
    private var estimateAlertMonitorTask: Task<Void, Never>?
    private var alarmNotificationGeneration = UUID()
    private var liveActivityStopwatchRefreshTask: Task<Void, Never>?
    private var liveActivityStopwatchRefreshGeneration = UUID()
    @Published private(set) var recentlyRestoredSessionIDs = Set<String>()
    private var sessionDeletionTask: Task<Void, Never>?
    private var sessionDeletionWorkerTask: Task<Void, Never>?
    private var recentlyDeletedDeletionTask: Task<Void, Never>?
    private var recentlyDeletedDeletionWorkerTask: Task<Void, Never>?
    private var pendingDeletionRequests: [PendingDeletionRequest] = []
    private var pendingRecentlyDeletedDeletionRequests:
        [PendingRecentlyDeletedDeletionRequest] = []
    private var recentlyDeletedRestoreTask: Task<Void, Never>?
    private var recentlyDeletedRestoreWorkerTask: Task<Void, Never>?
    private var pendingRecentlyDeletedRestoreRequests:
        [PendingRecentlyDeletedRestoreRequest] = []
    private var deletionBackgroundTask = UIBackgroundTaskIdentifier.invalid
    private static let deletionUndoDuration: TimeInterval = 5
    private static let restoreUndoDuration: TimeInterval = 5
    private var hasLoadedRecentlyDeletedPage = false
    private var hasLoadedSleepHistory = false
    private var hasLoadedTimeHistoryPage = false

    init() {
        refreshFromPersistence()
        let cachedSleepRecords = TimerCloudCache.loadSleepHistory()
        if !cachedSleepRecords.isEmpty {
            sleepRecords = cachedSleepRecords
            hasLoadedSleepHistory = true
        }
        let cachedDeletedSessions = TimerCloudCache.loadRecentlyDeleted()
        if !cachedDeletedSessions.isEmpty {
            var deletedSessions: [(session: TrackedSession, deletedAt: Date?)] = []
            for cloudSession in cachedDeletedSessions {
                guard let session = try? makeTrackedSession(from: cloudSession) else { continue }
                deletedSessions.append((
                    session: session,
                    deletedAt: cloudSession.backedUpAt.flatMap { parseISO8601($0) }
                ))
            }
            recentlyDeletedSessions = deletedSessions.map(\.session)
            recentlyDeletedAtBySessionID = Dictionary(
                uniqueKeysWithValues: deletedSessions.compactMap { record in
                    record.deletedAt.map { (record.session.id, $0) }
                }
            )
            recentlyDeletedTotalCount = deletedSessions.count
            hasLoadedRecentlyDeletedPage = true
        }
        restorePendingDeletions()
        restorePendingRecentlyDeletedDeletions()
        restorePendingRecentlyDeletedRestores()
        restoreGoogleSignIn()
    }

    var isSignedIn: Bool { googleUser != nil }

    var hasMoreSessionHistory: Bool { sessionHistoryNextOffset != nil }
    var hasMoreSleepHistory: Bool { hasLoadedSleepHistory && sleepHistoryNextOffset != nil }
    var hasMoreRecentlyDeletedSessions: Bool { recentlyDeletedNextOffset != nil }

    func loadRecentlyDeletedSessions() async {
        guard !hasLoadedRecentlyDeletedPage else { return }
        await requestRecentlyDeletedPage(at: 0, replacingLoadedSessions: true)
    }

    func loadMoreRecentlyDeletedSessions() async {
        guard let offset = recentlyDeletedNextOffset else { return }
        await requestRecentlyDeletedPage(at: offset, replacingLoadedSessions: false)
    }

    private func requestRecentlyDeletedPage(
        at offset: Int,
        replacingLoadedSessions: Bool
    ) async {
        guard !isLoadingRecentlyDeleted else { return }
        isLoadingRecentlyDeleted = true
        defer { isLoadingRecentlyDeleted = false }
        recentlyDeletedLoadError = nil
        guard googleUser != nil else {
            recentlyDeletedLoadError = "Sign in with Google to view recently deleted sessions."
            return
        }
        do {
            let idToken = try await freshIDToken()
            let result: DeletedSessionsData = try await syncClient.request(
                action: "getDeletedSessions",
                parameters: [offset],
                idToken: idToken
            )
            let deletedSessions = try result.sessions.map { cloudSession in
                (
                    session: try makeTrackedSession(from: cloudSession),
                    deletedAt: cloudSession.backedUpAt.flatMap { parseISO8601($0) }
                )
            }
            if replacingLoadedSessions {
                recentlyDeletedSessions = []
                recentlyDeletedAtBySessionID = [:]
            }
            recentlyDeletedTotalCount = result.totalCount ??
                max(recentlyDeletedTotalCount, offset + result.sessions.count)
            let existingIDs = Set(recentlyDeletedSessions.map(\.id))
            let newSessions = deletedSessions.filter { !existingIDs.contains($0.session.id) }
            recentlyDeletedSessions.append(contentsOf: newSessions.map(\.session))
            recentlyDeletedAtBySessionID.merge(
                Dictionary(uniqueKeysWithValues: newSessions.compactMap { record in
                    record.deletedAt.map { (record.session.id, $0) }
                }),
                uniquingKeysWith: { _, latest in latest }
            )
            if let nextOffset = result.nextOffset, nextOffset <= offset {
                throw GoogleAppsScriptClientError.invalidResponse
            }
            recentlyDeletedNextOffset = result.nextOffset
            hasLoadedRecentlyDeletedPage = true
            if offset == 0 {
                TimerCloudCache.saveRecentlyDeleted(result.sessions)
            }
        } catch {
            recentlyDeletedLoadError =
                "Recently deleted sessions could not be loaded: \(error.localizedDescription)"
        }
    }

    private func reloadRecentlyDeletedSessions() async {
        recentlyDeletedSessions = []
        recentlyDeletedAtBySessionID = [:]
        recentlyDeletedTotalCount = 0
        recentlyDeletedNextOffset = nil
        hasLoadedRecentlyDeletedPage = false
        await loadRecentlyDeletedSessions()
    }

    func loadSleepHistoryIfNeeded() async {
        guard !hasLoadedSleepHistory else { return }
        await requestSleepHistoryPage(at: 0, replacingLoadedRecords: true)
    }

    func loadMoreSleepHistory() async {
        guard hasLoadedSleepHistory, let offset = sleepHistoryNextOffset else { return }
        await requestSleepHistoryPage(at: offset, replacingLoadedRecords: false)
    }

    private func requestSleepHistoryPage(
        at offset: Int,
        replacingLoadedRecords: Bool
    ) async {
        guard !isLoadingSleepHistory else { return }
        isLoadingSleepHistory = true
        defer { isLoadingSleepHistory = false }
        sleepHistoryLoadError = nil
        guard googleUser != nil else {
            sleepHistoryLoadError = "Sign in with Google to load sleep history."
            return
        }
        do {
            let idToken = try await freshIDToken()
            let result: SleepHistoryPageData = try await syncClient.request(
                action: "getSleepHistoryPage",
                parameters: [offset],
                idToken: idToken
            )
            if replacingLoadedRecords {
                sleepRecords = []
            }
            var recordsByID = Dictionary(
                uniqueKeysWithValues: sleepRecords.map { ($0.id, $0) }
            )
            for record in result.sleepRecords {
                recordsByID[record.id] = record
            }
            sleepRecords = recordsByID.values.sorted {
                ($0.wakeUpDate, $0.wakeUpTime) > ($1.wakeUpDate, $1.wakeUpTime)
            }
            if let nextOffset = result.nextOffset, nextOffset <= offset {
                throw GoogleAppsScriptClientError.invalidResponse
            }
            sleepHistoryNextOffset = result.nextOffset
            hasLoadedSleepHistory = true
            TimerCloudCache.saveSleepHistory(sleepRecords)
        } catch {
            sleepHistoryLoadError =
                "Sleep history could not be loaded: \(error.localizedDescription)"
        }
    }

    func loadMoreSessionHistory() async {
        guard let offset = sessionHistoryNextOffset,
              !isLoadingSessionHistory else {
            return
        }
        isLoadingSessionHistory = true
        defer { isLoadingSessionHistory = false }
        sessionHistoryLoadError = nil
        guard googleUser != nil else {
            sessionHistoryLoadError = "Sign in with Google to load more sessions."
            return
        }
        do {
            let idToken = try await freshIDToken()
            let result: SessionHistoryPageData = try await syncClient.request(
                action: "getSessionHistoryPage",
                parameters: [offset],
                idToken: idToken
            )
            if let nextOffset = result.nextOffset, nextOffset <= offset {
                throw GoogleAppsScriptClientError.invalidResponse
            }
            let loadedSessions = try result.sessions.map {
                try makeTrackedSession(from: $0)
            }
            var sessionsByID = Dictionary(
                uniqueKeysWithValues: sessions.map { ($0.id, $0) }
            )
            loadedSessions.forEach { sessionsByID[$0.id] = $0 }
            sessions = sessionsByID.values.sorted {
                if $0.startedAt != $1.startedAt {
                    return $0.startedAt > $1.startedAt
                }
                return $0.id < $1.id
            }
            try TimerPersistence.save(sessions: sessions, activeSession: activeSession)
            sessionHistoryNextOffset = result.nextOffset
            TimerPersistence.saveSessionHistoryOffset(result.nextOffset)
        } catch {
            sessionHistoryLoadError =
                "Session history could not be loaded: \(error.localizedDescription)"
        }
    }

    func loadTimeHistoryIfNeeded() async {
        guard !hasLoadedTimeHistoryPage, !isLoadingSessionHistory else { return }
        hasLoadedTimeHistoryPage = true
        sessionHistoryLoadError = nil
        await loadMoreSessionHistory()
        if sessionHistoryLoadError != nil {
            hasLoadedTimeHistoryPage = false
        }
    }

    @discardableResult
    func restoreRecentlyDeletedSessions(_ sessionIDs: Set<String>) async -> Bool {
        guard !sessionIDs.isEmpty, !isRestoringRecentlyDeleted else { return false }
        var sessionIDsToRestore = sessionIDs
        var didExpandInterruptionActivities = true
        while didExpandInterruptionActivities {
            didExpandInterruptionActivities = false
            for deletedSession in recentlyDeletedSessions {
                guard let parentID = deletedSession.interruptionParentSessionID else {
                    continue
                }
                if sessionIDsToRestore.contains(deletedSession.id) ||
                    sessionIDsToRestore.contains(parentID) {
                    if sessionIDsToRestore.insert(deletedSession.id).inserted {
                        didExpandInterruptionActivities = true
                    }
                    if sessionIDsToRestore.insert(parentID).inserted {
                        didExpandInterruptionActivities = true
                    }
                }
            }
        }
        sessionIDsToRestore.subtract(sessions.map(\.id))
        let availableSessionIDs = Set(recentlyDeletedSessions.map(\.id))
            .subtracting(pendingRecentlyDeletedSessionDeletionIDs)
            .subtracting(recentlyRestoredSessionIDs)
        guard sessionIDsToRestore.isSubset(of: availableSessionIDs) else {
            errorMessage = "Some deleted sessions are no longer available. Refresh the list and try again."
            return false
        }

        let restoredSessions = recentlyDeletedSessions.filter {
            sessionIDsToRestore.contains($0.id)
        }
        let existingSessionIDs = Set(sessions.map(\.id))
        let newlyAddedSessions = restoredSessions.filter {
            !existingSessionIDs.contains($0.id)
        }
        let updatedSessions = (sessions + newlyAddedSessions).sorted {
            $0.startedAt > $1.startedAt
        }
        let undoDeadline = Date().addingTimeInterval(Self.restoreUndoDuration)
        let request = PendingRecentlyDeletedRestoreRequest.sessions(
            sessionIDsToRestore,
            optimisticallyAddedSessionIDs: Set(newlyAddedSessions.map(\.id)),
            undoDeadline: undoDeadline
        )
        let updatedRequests = pendingRecentlyDeletedRestoreRequests + [request]
        do {
            try TimerPersistence.savePendingRecentlyDeletedRestores(updatedRequests)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
        do {
            try TimerPersistence.save(sessions: updatedSessions, activeSession: activeSession)
        } catch {
            do {
                try TimerPersistence.savePendingRecentlyDeletedRestores(
                    pendingRecentlyDeletedRestoreRequests
                )
            } catch {
                errorMessage =
                    "The restore could not be saved, and its pending request could not be cleared: \(error.localizedDescription)"
                return false
            }
            errorMessage = error.localizedDescription
            return false
        }

        sessions = updatedSessions
        pendingRecentlyDeletedRestoreRequests = updatedRequests
        recentlyRestoredSessionIDs.formUnion(sessionIDsToRestore)
        restoreStatusCount = sessionIDsToRestore.count
        restoreUndoSessionIDs = sessionIDsToRestore
        restoreUndoDeadline = undoDeadline
        isRestoreStatusDismissed = false
        startRecentlyDeletedRestoreWorkerIfNeeded()
        return true
    }

    @discardableResult
    func undoRecentlyDeletedRestore() async -> Bool {
        guard let deadline = restoreUndoDeadline,
              deadline > Date(),
              !restoreUndoSessionIDs.isEmpty,
              !isRestoringRecentlyDeleted else { return false }
        let sessionIDs = restoreUndoSessionIDs
        let requestsToKeep = pendingRecentlyDeletedRestoreRequests.filter {
            $0.sessionIDs.isDisjoint(with: sessionIDs)
        }
        let optimisticallyAddedIDs = pendingRecentlyDeletedRestoreRequests
            .filter { !$0.sessionIDs.isDisjoint(with: sessionIDs) }
            .reduce(into: Set<String>()) {
                $0.formUnion($1.optimisticallyAddedSessionIDs)
            }
        let updatedSessions = sessions.filter {
            !optimisticallyAddedIDs.contains($0.id)
        }
        do {
            try TimerPersistence.savePendingRecentlyDeletedRestores(requestsToKeep)
        } catch {
            errorMessage = "Restore undo failed: \(error.localizedDescription)"
            return false
        }
        do {
            try TimerPersistence.save(sessions: updatedSessions, activeSession: activeSession)
        } catch {
            do {
                try TimerPersistence.savePendingRecentlyDeletedRestores(
                    pendingRecentlyDeletedRestoreRequests
                )
            } catch {
                errorMessage =
                    "Restore undo failed, and its pending request could not be restored: \(error.localizedDescription)"
                return false
            }
            errorMessage = "Restore undo failed: \(error.localizedDescription)"
            return false
        }

        pendingRecentlyDeletedRestoreRequests = requestsToKeep
        sessions = updatedSessions
        recentlyRestoredSessionIDs.subtract(sessionIDs)
        restoreStatusCount = 0
        restoreUndoSessionIDs.removeAll()
        restoreUndoDeadline = nil
        recentlyDeletedRestoreTask?.cancel()
        recentlyDeletedRestoreTask = nil
        startRecentlyDeletedRestoreWorkerIfNeeded()
        return true
    }

    @discardableResult
    func queueRecentlyDeletedSessionDeletion(_ sessionIDs: Set<String>) -> Bool {
        guard !sessionIDs.isEmpty else { return false }
        let availableSessionIDs = Set(recentlyDeletedSessions.map(\.id))
            .subtracting(pendingRecentlyDeletedSessionDeletionIDs)
            .subtracting(recentlyRestoredSessionIDs)
        guard sessionIDs.isSubset(of: availableSessionIDs) else {
            errorMessage = "Some deleted sessions are no longer available. Refresh the list and try again."
            return false
        }

        let now = Date()
        let executeAfter = now.addingTimeInterval(Self.deletionUndoDuration)
        let request = PendingRecentlyDeletedDeletionRequest.sessions(
            sessionIDs,
            executeAfter: executeAfter
        )
        let updatedRequests = resetRecentlyDeletedDeletionUndoWindow(
            in: pendingRecentlyDeletedDeletionRequests,
            until: executeAfter,
            after: now
        ) + [request]
        do {
            try TimerPersistence.savePendingRecentlyDeletedDeletions(updatedRequests)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }

        pendingRecentlyDeletedDeletionRequests = updatedRequests
        refreshRecentlyDeletedDeletionUndoAvailability(at: now)
        pendingRecentlyDeletedSessionDeletionIDs.formUnion(sessionIDs)
        undoableRecentlyDeletedSessionDeletionIDs.formUnion(sessionIDs)
        isDeletionStatusDismissed = false
        startRecentlyDeletedDeletionWorkerIfNeeded()
        return true
    }

    var isRestoreStatusVisible: Bool {
        !isRestoreStatusDismissed &&
            restoreStatusCount > 0 &&
            (restoreUndoDeadline ?? .distantPast) > Date()
    }

    private func refreshRestoreUndoAvailability(at date: Date) {
        guard let deadline = restoreUndoDeadline, deadline <= date else { return }
        restoreUndoSessionIDs.removeAll()
        restoreUndoDeadline = nil
        restoreStatusCount = 0
    }

    func dismissRestoreStatus() {
        isRestoreStatusDismissed = true
    }

    private func mutateRecentlyDeletedSessions(
        _ sessionIDs: Set<String>,
        action: String
    ) async -> Bool {
        guard !sessionIDs.isEmpty else { return false }
        do {
            let idToken = try await freshIDToken()
            let result: DeletedSessionsMutationResult = try await syncClient.request(
                action: action,
                parameters: [sessionIDs.sorted()],
                idToken: idToken
            )
            guard result.changedCount == sessionIDs.count else {
                throw GoogleAppsScriptClientError.rejected(
                    "Some deleted sessions were no longer in the backup. Refresh the list and try again."
                )
            }
            recentlyDeletedSessions.removeAll {
                sessionIDs.contains($0.id)
            }
            recentlyDeletedTotalCount = max(0, recentlyDeletedTotalCount - sessionIDs.count)
            recentlyDeletedAtBySessionID = recentlyDeletedAtBySessionID.filter {
                !sessionIDs.contains($0.key)
            }
            if action == "restoreDeletedSessions" {
                await synchronizeAfterCurrentSync()
            }
            await reloadRecentlyDeletedSessions()
            return true
        } catch {
            errorMessage = "Recently deleted sessions could not be updated: \(error.localizedDescription)"
            return false
        }
    }

    private func synchronizeAfterCurrentSync() async {
        while true {
            if isSyncing {
                await withCheckedContinuation { continuation in
                    syncCompletionWaiters.append(continuation)
                }
                continue
            }

            await synchronize()
            if !isSyncing { return }
        }
    }

    var undoableDeletionCount: Int {
        undoableSessionDeletionIDs.count +
            undoableIntervalDeletionIDs.count +
            undoableRecentlyDeletedSessionDeletionIDs.count
    }

    var isDeletionStatusVisible: Bool {
        !isDeletionStatusDismissed &&
            (!undoableSessionDeletionIDs.isEmpty ||
                !undoableIntervalDeletionIDs.isEmpty ||
                !undoableRecentlyDeletedSessionDeletionIDs.isEmpty)
    }

    var sessionsForDisplay: [TrackedSession] {
        sessions.filter { !pendingSessionDeletionIDs.contains($0.id) }
    }

    var sessionsForAnalysis: [TrackedSession] {
        guard let activeSession else {
            return sessionsForDisplay
        }
        return sessionsForDisplay.filter { $0.id != activeSession.id } + [activeSession]
    }

    func taskElapsed(for session: TrackedSession, at date: Date) -> TimeInterval {
        completedTaskWork(for: session, at: date) + session.elapsed(at: date)
    }

    func completedTaskWork(for session: TrackedSession, at date: Date) -> TimeInterval {
        previousTaskWork(for: session, at: date)
    }

    var pausedSessionsForDisplay: [TrackedSession] {
        sessionsForDisplay
            .filter { $0.endedAt == nil && $0.isPaused && $0.id != activeSession?.id }
            .sorted { $0.startedAt > $1.startedAt }
    }

    func setAppIsForeground(_ isForeground: Bool) {
        let becameForeground = isForeground && !isAppForeground
        isAppForeground = isForeground
        synchronizeLiveActivityStopwatchRefresh()
        if !isForeground {
            estimateAlertMonitorTask?.cancel()
            estimateAlertMonitorTask = nil
            foregroundSyncGeneration = UUID()
            foregroundSyncTask?.cancel()
            foregroundSyncTask = nil
            return
        }
        if becameForeground {
            lastForegroundSyncAt = Date()
            if let activeSession,
               !sessionIDsMatch(activeLiveActivity?.attributes.sessionID, activeSession.id) {
                startLiveActivity(for: activeSession)
            }
            refreshTimerLiveActivityOnForeground()
        }
        if let activeSession {
            startEstimateAlertMonitor(for: activeSession)
            ensureEstimateNotification(for: activeSession)
        }
        startSessionDeletionWorkerIfNeeded()
        startRecentlyDeletedDeletionWorkerIfNeeded()
        startRecentlyDeletedRestoreWorkerIfNeeded()
        guard foregroundSyncTask == nil else { return }

        let generation = UUID()
        foregroundSyncGeneration = generation
        foregroundSyncTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 60_000_000_000)
                } catch {
                    break
                }
                guard let self,
                      self.isAppForeground,
                      self.foregroundSyncGeneration == generation else {
                    break
                }
                await self.syncActiveSessionDuration()
                if Date().timeIntervalSince(self.lastForegroundSyncAt) >= 120 {
                    self.lastForegroundSyncAt = Date()
                    await self.synchronize()
                }
            }
            guard let self, self.foregroundSyncGeneration == generation else { return }
            self.foregroundSyncTask = nil
        }
    }

    func signIn() {
        guard let presenter = presentingViewController() else {
            errorMessage = "Google sign-in could not open. Close and reopen the app, then try again."
            return
        }

        GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { [weak self] result, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let error {
                    self.errorMessage = "Google sign-in failed: \(error.localizedDescription)"
                    return
                }
                guard let user = result?.user else {
                    self.errorMessage = "Google sign-in did not return an account."
                    return
                }
                self.setGoogleUser(user)
                await self.synchronize()
            }
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        googleUser = nil
        accountEmail = nil
        syncMessage = "Sign in with Google to sync your sessions."
    }

    func start(
        activity: String,
        details: String? = nil,
        category: String,
        timerMode: SessionTimerMode,
        estimatedDurationSeconds: Int?,
        taskID: String? = nil
    ) {
        let trimmedActivity = category == ActivityCategory.sleep.rawValue
            ? ActivityCategory.sleepActivityTitle
            : activity.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetails = details?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedActivity.isEmpty else {
            errorMessage = "Enter an activity before starting the timer."
            return
        }
        guard activeSession == nil else {
            errorMessage = "A timer is already running."
            return
        }
        if let estimatedDurationSeconds,
           !(1...24 * 60 * 60).contains(estimatedDurationSeconds) {
            errorMessage = "Estimated time must be between one second and 24 hours."
            return
        }
        if timerMode == .timer && (estimatedDurationSeconds ?? 0) < 1 {
            errorMessage = "Set a timer duration of at least one second."
            return
        }
        guard activeLiveActivity == nil else {
            errorMessage = "Another timer Live Activity is already active. Stop it before starting a new one."
            return
        }

        let startDate = Date()
        let sessionID = UUID()
        let taskIdentifier = taskID ?? UUID().uuidString
        let taskEstimateChangeCount = sessions
            .filter { $0.taskIdentifier == taskIdentifier }
            .reduce(0) { $0 + $1.sessionEstimateChangeCount }
        let session = TrackedSession(
            id: sessionID.uuidString,
            taskID: taskIdentifier,
            activity: trimmedActivity,
            details: trimmedDetails?.isEmpty == false ? trimmedDetails : nil,
            category: category,
            startedAt: startDate,
            timerMode: timerMode,
            estimatedDurationSeconds: estimatedDurationSeconds,
            initialEstimatedDurationSeconds: estimatedDurationSeconds,
            taskEstimateChangeCount: taskEstimateChangeCount,
            segments: [TrackedSegment(startedAt: startDate)]
        )
        activeSession = session
        saveState()
        enqueue(.start, sessionID: session.id, at: startDate, sessionSnapshot: session)
        startLiveActivity(for: session)
        scheduleEstimateNotification(for: session)
        Task { await synchronize() }
    }

    @discardableResult
    func addManualCompletedSession(
        activity: String,
        details: String?,
        category: String,
        startedAt: Date,
        durationSeconds: Int
    ) -> TrackedSession? {
        let normalizedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedCategory.isEmpty else {
            errorMessage = "Choose a category before adding the session."
            return nil
        }
        let normalizedActivity = normalizedCategory.caseInsensitiveCompare(
            ActivityCategory.sleep.rawValue
        ) == .orderedSame
            ? ActivityCategory.sleepActivityTitle
            : activity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedActivity.isEmpty else {
            errorMessage = "Enter an activity before adding the session."
            return nil
        }
        guard (1...(24 * 60 * 60)).contains(durationSeconds) else {
            errorMessage = "Session duration must be between one second and 24 hours."
            return nil
        }
        let normalizedDetails = details?.trimmingCharacters(in: .whitespacesAndNewlines)

        let endedAt = startedAt.addingTimeInterval(TimeInterval(durationSeconds))
        guard endedAt <= Date() else {
            errorMessage = "The manually added session must end in the past."
            return nil
        }

        let sessionID = UUID()
        let session = TrackedSession(
            id: sessionID.uuidString,
            taskID: sessionID.uuidString,
            activity: normalizedActivity,
            details: normalizedDetails?.isEmpty == false ? normalizedDetails : nil,
            category: normalizedCategory,
            startedAt: startedAt,
            timerMode: .stopwatch,
            endedAt: endedAt,
            segments: [TrackedSegment(startedAt: startedAt, endedAt: endedAt)]
        )
        let updatedSessions = (sessions + [session]).sorted {
            $0.startedAt == $1.startedAt
                ? $0.id < $1.id
                : $0.startedAt > $1.startedAt
        }
        let syncAction = TimerSyncAction(
            id: UUID().uuidString,
            type: .start,
            sessionID: session.id,
            timestamp: startedAt
        )

        do {
            try TimerPersistence.enqueue(syncAction)
        } catch {
            errorMessage = "The manually added session could not be queued for syncing: \(error.localizedDescription)"
            return nil
        }
        do {
            try TimerPersistence.save(sessions: updatedSessions, activeSession: activeSession)
        } catch {
            let saveError = error
            do {
                try TimerPersistence.removePendingAction(id: syncAction.id)
            } catch {
                errorMessage =
                    "The manually added session could not be saved (\(saveError.localizedDescription)), and its sync request could not be cleared (\(error.localizedDescription))."
                return nil
            }
            errorMessage = "The manually added session could not be saved: \(saveError.localizedDescription)"
            return nil
        }

        sessions = updatedSessions
        Task { await synchronize() }
        return session
    }

    func updateActiveSessionEstimate(_ estimatedDurationSeconds: Int) {
        guard let session = activeSession,
              session.isPaused,
              (1...24 * 60 * 60).contains(estimatedDurationSeconds) else {
            errorMessage = "Pause the timer and set an estimate between one second and 24 hours."
            return
        }
        guard session.estimatedDurationSeconds != estimatedDurationSeconds else { return }

        let sessionEstimateChangeCount = session.sessionEstimateChangeCount +
            (session.estimatedDurationSeconds == nil ? 0 : 1)
        let taskEstimateChangeCount = sessions
            .filter {
                $0.taskIdentifier == session.taskIdentifier && $0.id != session.id
            }
            .reduce(0) { $0 + $1.sessionEstimateChangeCount } +
            sessionEstimateChangeCount
        let initialEstimatedDurationSeconds = session.initialEstimatedDurationSeconds ??
            (session.sessionEstimateChangeCount == 0 ? session.estimatedDurationSeconds : nil)

        let updatedSession = TrackedSession(
            id: session.id,
            taskID: session.taskIdentifier,
            activity: session.activity,
            details: session.details,
            category: session.category,
            startedAt: session.startedAt,
            timerMode: session.timerMode,
            estimatedDurationSeconds: estimatedDurationSeconds,
            initialEstimatedDurationSeconds: initialEstimatedDurationSeconds,
            sessionEstimateChangeCount: sessionEstimateChangeCount,
            taskEstimateChangeCount: taskEstimateChangeCount,
            endedAt: session.endedAt,
            elapsedBeforePause: session.elapsedBeforePause,
            lastResumedAt: session.lastResumedAt,
            pausedAt: session.pausedAt,
            segments: session.segments
        )
        activeSession = updatedSession
        saveState()

        if let activity = liveActivity,
           sessionIDsMatch(activity.attributes.sessionID, updatedSession.id) {
            var state = activity.content.state
            state.timerDurationSeconds = updatedSession.timerMode == .timer
                ? TimeInterval(estimatedDurationSeconds)
                : nil
            state.countdownEndDate = nil
            state.isOvertime = updatedSession.timerMode == .timer &&
                TimerCountdownTimeline.isEstimateReached(
                    elapsed: updatedSession.elapsedBeforePause,
                    duration: TimeInterval(estimatedDurationSeconds)
                )
            Task {
                await activity.update(
                    ActivityContent(state: state, staleDate: nil)
                )
            }
        }
        guard enqueueEstimateUpdate(
            sessionID: updatedSession.id,
            estimatedDurationSeconds: estimatedDurationSeconds
        ) else { return }
        Task { await synchronize() }
    }

    @discardableResult
    func updateSessionInterruption(_ session: TrackedSession, seconds: Int) -> Bool {
        guard session.endedAt != nil,
              seconds >= 0,
              TimeInterval(seconds) <= session.totalElapsed(at: session.endedAt ?? Date()) else {
            errorMessage = "Interruption must be between zero and the session's total duration."
            return false
        }
        guard let index = sessions.firstIndex(where: { $0.id == session.id }) else {
            errorMessage = "The session could not be found. Refresh the session history and try again."
            return false
        }
        let allocatedInterruptionSeconds = sessions
            .filter { $0.interruptionParentSessionID == session.id }
            .reduce(0) { $0 + Int($1.duration.rounded(.up)) }
        guard allocatedInterruptionSeconds <= seconds else {
            errorMessage =
                "Reduce or remove the categorized interruption activities before lowering this duration."
            return false
        }
        guard sessions[index].interruptionOverrideSeconds != seconds else { return true }

        guard enqueueInterruptionUpdate(
            sessionID: session.id,
            interruptionSeconds: seconds
        ) else {
            return false
        }

        var updatedSession = sessions[index]
        updatedSession.interruptionOverrideSeconds = seconds
        let totalDuration = updatedSession.totalElapsed(at: updatedSession.endedAt ?? Date())
        let otherActivity = updatedSession.otherActivityDuringPauses(
            at: updatedSession.endedAt ?? Date(),
            excluding: sessions
        )
        let boundedOtherActivity = min(
            otherActivity,
            max(0, totalDuration - TimeInterval(seconds))
        )
        updatedSession.actualWorkOverrideSeconds = max(
            0,
            totalDuration - TimeInterval(seconds) - boundedOtherActivity
        )
        sessions[index] = updatedSession
        saveState()
        Task { await synchronize() }
        return true
    }

    @discardableResult
    func addInterruptionActivity(
        to parentSessionID: String,
        activity: String,
        details: String?,
        category: String,
        durationSeconds: Int
    ) -> TrackedSession? {
        guard let parent = sessions.first(where: {
            $0.id == parentSessionID &&
                $0.endedAt != nil &&
                $0.interruptionParentSessionID == nil
        }), let endedAt = parent.endedAt else {
            errorMessage = "The completed session could not be found. Refresh the session history and try again."
            return nil
        }

        let normalizedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedCategory.isEmpty else {
            errorMessage = "Choose a category before adding the activity."
            return nil
        }
        let normalizedActivity = normalizedCategory.caseInsensitiveCompare(
            ActivityCategory.sleep.rawValue
        ) == .orderedSame
            ? ActivityCategory.sleepActivityTitle
            : activity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedActivity.isEmpty else {
            errorMessage = "Enter an activity before adding it."
            return nil
        }
        guard (1...(24 * 60 * 60)).contains(durationSeconds) else {
            errorMessage = "Activity duration must be between one second and 24 hours."
            return nil
        }
        let normalizedDetails = details?.trimmingCharacters(in: .whitespacesAndNewlines)

        let existingActivitySeconds = sessions
            .filter { $0.interruptionParentSessionID == parent.id }
            .reduce(0) { $0 + Int($1.duration.rounded(.up)) }
        let interruptionSeconds = Int(
            parent.interruption(at: endedAt, excluding: sessions).rounded(.down)
        )
        guard existingActivitySeconds + durationSeconds <= interruptionSeconds else {
            errorMessage =
                "The categorized activities cannot exceed the session's interruption time."
            return nil
        }
        guard let segments = interruptionActivitySegments(
            for: parent,
            durationSeconds: durationSeconds,
            excluding: sessions
        ), let firstSegment = segments.first,
           let lastSegment = segments.last,
           let activityEnd = lastSegment.endedAt else {
            errorMessage =
                "There is not enough untracked paused time to fit this activity. Reduce its duration or remove another overlapping session."
            return nil
        }

        let sessionID = UUID().uuidString
        let activitySession = TrackedSession(
            id: sessionID,
            taskID: sessionID,
            activity: normalizedActivity,
            details: normalizedDetails?.isEmpty == false ? normalizedDetails : nil,
            category: normalizedCategory,
            startedAt: firstSegment.startedAt,
            timerMode: .stopwatch,
            endedAt: activityEnd,
            elapsedBeforePause: TimeInterval(durationSeconds),
            segments: segments,
            interruptionParentSessionID: parent.id
        )
        let updatedSessions = (sessions + [activitySession]).sorted {
            $0.startedAt == $1.startedAt
                ? $0.id < $1.id
                : $0.startedAt > $1.startedAt
        }
        let syncAction = TimerSyncAction(
            id: UUID().uuidString,
            type: .start,
            sessionID: activitySession.id,
            timestamp: activitySession.startedAt
        )
        do {
            try TimerPersistence.enqueue(syncAction)
        } catch {
            errorMessage = "The interruption activity could not be queued for syncing: \(error.localizedDescription)"
            return nil
        }
        do {
            try TimerPersistence.save(sessions: updatedSessions, activeSession: activeSession)
        } catch {
            let saveError = error
            do {
                try TimerPersistence.removePendingAction(id: syncAction.id)
            } catch {
                errorMessage =
                    "The interruption activity could not be saved (\(saveError.localizedDescription)), and its sync request could not be cleared (\(error.localizedDescription))."
                return nil
            }
            errorMessage = "The interruption activity could not be saved: \(saveError.localizedDescription)"
            return nil
        }

        sessions = updatedSessions
        Task { await synchronize() }
        return activitySession
    }

    private func interruptionActivitySegments(
        for parent: TrackedSession,
        durationSeconds: Int,
        excluding visibleSessions: [TrackedSession]
    ) -> [TrackedSegment]? {
        guard let parentEnd = parent.endedAt else { return nil }
        let pauses = parent.pausedIntervals(at: parentEnd)
        let occupiedIntervals = visibleSessions
            .filter { $0.id != parent.id }
            .flatMap { trackedWorkIntervals(for: $0, at: parentEnd) }
        var remainingSeconds = durationSeconds
        var allocatedSegments: [TrackedSegment] = []

        for pause in pauses {
            let blockedIntervals = occupiedIntervals
                .compactMap { interval -> DateInterval? in
                    let start = max(pause.start, interval.start)
                    let end = min(pause.end, interval.end)
                    return end > start ? DateInterval(start: start, end: end) : nil
                }
                .sorted { $0.start < $1.start }
            var cursor = pause.start
            var openIntervals: [DateInterval] = []
            for blocked in blockedIntervals {
                if blocked.start > cursor {
                    openIntervals.append(
                        DateInterval(start: cursor, end: blocked.start)
                    )
                }
                cursor = max(cursor, blocked.end)
            }
            if cursor < pause.end {
                openIntervals.append(DateInterval(start: cursor, end: pause.end))
            }

            for interval in openIntervals where remainingSeconds > 0 {
                let availableSeconds = max(0, Int(interval.duration.rounded(.down)))
                let segmentSeconds = min(remainingSeconds, availableSeconds)
                guard segmentSeconds > 0 else { continue }
                let segmentStart = interval.start
                let segmentEnd = segmentStart.addingTimeInterval(
                    TimeInterval(segmentSeconds)
                )
                allocatedSegments.append(
                    TrackedSegment(startedAt: segmentStart, endedAt: segmentEnd)
                )
                remainingSeconds -= segmentSeconds
            }
        }

        return remainingSeconds == 0 ? allocatedSegments : nil
    }

    private func trackedWorkIntervals(
        for session: TrackedSession,
        at date: Date
    ) -> [DateInterval] {
        if session.segments.isEmpty {
            guard !session.isPaused else { return [] }
            let end = min(session.endedAt ?? date, date)
            return end > session.startedAt
                ? [DateInterval(start: session.startedAt, end: end)]
                : []
        }

        return session.segments.compactMap { segment in
            let end = min(
                segment.endedAt ?? (session.isPaused ? segment.startedAt : date),
                date
            )
            guard end > segment.startedAt else { return nil }
            return DateInterval(start: segment.startedAt, end: end)
        }
    }

    func continueCompletedSession(
        _ session: TrackedSession,
        sourceGeometryID: String
    ) {
        guard session.endedAt != nil else {
            errorMessage = "Only completed sessions can be continued."
            return
        }
        pendingSessionContinuationRequest = SessionContinuationRequest(
            session: session,
            sourceGeometryID: sourceGeometryID
        )
    }

    func takeSessionContinuationRequest(id: UUID) -> SessionContinuationRequest? {
        guard let request = pendingSessionContinuationRequest, request.id == id else {
            return nil
        }
        pendingSessionContinuationRequest = nil
        return request
    }

    func stop() async -> TrackedSession? {
        guard let session = activeSession,
              let sessionID = UUID(uuidString: session.id) else {
            errorMessage = "There is no running timer to stop."
            return nil
        }

        do {
            let stopResult = try await TimerActivityController.stop(
                sessionID: sessionID,
                activity: liveActivity
            )
            let completedSession = stopResult.session
            sessions.removeAll { $0.id == completedSession.id }
            sessions.insert(completedSession, at: 0)
            activeSession = nil
            liveActivity = nil
            if let message = stopResult.alarmCancellationMessage {
                errorMessage = message
            }
            TimerAlarmService.shared.stopAlert(cancelScheduledAlarm: false)
            Task { await synchronize() }
            return completedSession
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func resumePausedSession(id: String) async {
        guard activeSession == nil,
              let session = sessions.first(where: {
                  $0.id == id && $0.isPaused && $0.endedAt == nil
              }),
              let sessionID = UUID(uuidString: session.id) else {
            errorMessage = "That paused session is no longer available to resume."
            return
        }

        do {
            let result = try await TimerActivityController.togglePause(
                sessionID: sessionID,
                activity: nil
            )
            sessions.removeAll { $0.id == session.id }
            activeSession = result.session
            liveActivity = nil
            saveState()
            startLiveActivity(for: result.session)
            if let message = result.notificationResult.noticeMessage {
                errorMessage = message
            }
            await synchronize()
        } catch {
            refreshFromPersistence()
            errorMessage = error.localizedDescription
        }
    }

    func queueSessionDeletion(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty else { return }
        let childSessionIDs = Set(sessions
            .filter {
                guard let parentID = $0.interruptionParentSessionID else { return false }
                return sessionIDs.contains(parentID)
            }
            .map(\.id))
        let sessionIDsToDelete = sessionIDs.union(childSessionIDs)
        let newSessionIDs = sessionIDsToDelete.subtracting(pendingSessionDeletionIDs)
        guard !newSessionIDs.isEmpty else { return }
        let completedSessionIDs = Set(sessions.filter { $0.endedAt != nil }.map(\.id))
        guard newSessionIDs.isSubset(of: completedSessionIDs) else {
            errorMessage = "Only completed sessions can be deleted. Refresh the session list and try again."
            return
        }

        let supersededIntervals = pendingDeletionRequests.filter {
            $0.interval != nil && newSessionIDs.contains($0.sessionID)
        }
        let now = Date()
        let executeAfter = now.addingTimeInterval(5)
        let requestsToKeep = resetDeletionUndoWindow(
            in: pendingDeletionRequests.filter {
                !($0.interval != nil && newSessionIDs.contains($0.sessionID))
            },
            until: executeAfter,
            after: now
        )
        let requests = newSessionIDs.map {
            PendingDeletionRequest.session($0, executeAfter: executeAfter)
        }
        do {
            try persistDeletionRequests(requestsToKeep + requests)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        for request in supersededIntervals {
            if let interval = request.interval {
                pendingIntervalDeletionKeys.remove(interval.id)
            }
            undoableIntervalDeletionIDs.remove(request.id)
        }
        pendingSessionDeletionIDs.formUnion(newSessionIDs)
        undoableSessionDeletionIDs.formUnion(newSessionIDs)
        isDeletionStatusDismissed = false
        refreshDeletionUndoAvailability(at: now)
        startSessionDeletionWorkerIfNeeded()
    }

    func queueSessionIntervalDeletion(_ intervals: [SessionIntervalDeletion]) {
        guard !intervals.isEmpty else { return }
        let completedSessionIDs = Set(sessions.filter { $0.endedAt != nil }.map(\.id))
        guard intervals.allSatisfy({
            completedSessionIDs.contains($0.sessionID) &&
                !pendingSessionDeletionIDs.contains($0.sessionID) &&
                $0.end > $0.start
        }) else {
            errorMessage = "Only completed activity intervals can be deleted. Refresh the timeline and try again."
            return
        }

        let existingKeys = Set(pendingDeletionRequests.compactMap { $0.interval?.id })
        var knownKeys = existingKeys
        let newIntervals = intervals.filter { knownKeys.insert($0.id).inserted }
        guard !newIntervals.isEmpty else { return }
        let now = Date()
        let executeAfter = now.addingTimeInterval(5)
        let requests = newIntervals.map {
            PendingDeletionRequest.forInterval($0, executeAfter: executeAfter)
        }
        do {
            let updatedRequests = resetDeletionUndoWindow(
                in: pendingDeletionRequests,
                until: executeAfter,
                after: now
            )
            try persistDeletionRequests(updatedRequests + requests)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        pendingIntervalDeletionKeys.formUnion(newIntervals.map(\.id))
        undoableIntervalDeletionIDs.formUnion(requests.map(\.id))
        isDeletionStatusDismissed = false
        refreshDeletionUndoAvailability(at: now)
        startSessionDeletionWorkerIfNeeded()
    }

    func undoPendingSessionDeletion() {
        let now = Date()
        refreshDeletionUndoAvailability(at: now)
        refreshRecentlyDeletedDeletionUndoAvailability(at: now)
        guard isSessionDeletionUndoAvailable ||
                !undoableRecentlyDeletedSessionDeletionIDs.isEmpty else { return }
        let undoableRequests = pendingDeletionRequests.filter { request in
            guard request.executeAfter > now else { return false }
            if request.interval == nil {
                return undoableSessionDeletionIDs.contains(request.sessionID)
            }
            return undoableIntervalDeletionIDs.contains(request.id)
        }
        let requestIDs = Set(undoableRequests
            .filter { $0.interval != nil }
            .map(\.id))
        let sessionIDs = Set(undoableRequests
            .filter { $0.interval == nil }
            .map(\.sessionID))
        let undoableRequestIDs = Set(undoableRequests.map(\.id))
        let requestsToKeep = pendingDeletionRequests.filter { request in
            !undoableRequestIDs.contains(request.id)
        }
        let undoableRecentlyDeletedRequests = pendingRecentlyDeletedDeletionRequests.filter {
            $0.executeAfter > now &&
                !$0.sessionIDs.isDisjoint(with: undoableRecentlyDeletedSessionDeletionIDs)
        }
        let recentlyDeletedRequestIDs = Set(undoableRecentlyDeletedRequests.map(\.id))
        let recentlyDeletedRequestsToKeep = pendingRecentlyDeletedDeletionRequests.filter {
            !recentlyDeletedRequestIDs.contains($0.id)
        }
        do {
            try TimerPersistence.savePendingDeletionState(
                requestsToKeep,
                recentlyDeletedRequests: recentlyDeletedRequestsToKeep
            )
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        pendingSessionDeletionIDs.subtract(sessionIDs)
        for request in undoableRequests where requestIDs.contains(request.id) {
            if let interval = request.interval {
                pendingIntervalDeletionKeys.remove(interval.id)
            }
        }
        pendingDeletionRequests = requestsToKeep
        pendingDeletionCount = requestsToKeep.count
        for request in undoableRecentlyDeletedRequests {
            pendingRecentlyDeletedSessionDeletionIDs.subtract(request.sessionIDs)
        }
        pendingRecentlyDeletedDeletionRequests = recentlyDeletedRequestsToKeep
        undoableSessionDeletionIDs.removeAll()
        undoableIntervalDeletionIDs.removeAll()
        undoableRecentlyDeletedSessionDeletionIDs.removeAll()
        isSessionDeletionUndoAvailable = false
        sessionDeletionTask?.cancel()
        sessionDeletionTask = nil
        recentlyDeletedDeletionTask?.cancel()
        recentlyDeletedDeletionTask = nil
        scheduleSessionDeletionWorker()
        startRecentlyDeletedDeletionWorkerIfNeeded()
        startRecentlyDeletedRestoreWorkerIfNeeded()
    }

    private func resetDeletionUndoWindow(
        in requests: [PendingDeletionRequest],
        until deadline: Date,
        after now: Date
    ) -> [PendingDeletionRequest] {
        requests.map { request in
            let isUndoable = request.interval == nil
                ? undoableSessionDeletionIDs.contains(request.sessionID)
                : undoableIntervalDeletionIDs.contains(request.id)
            guard isUndoable, request.executeAfter > now else { return request }
            var updatedRequest = request
            updatedRequest.executeAfter = deadline
            return updatedRequest
        }
    }

    private func refreshDeletionUndoAvailability(at date: Date) {
        let unexpiredSessionIDs = Set(pendingDeletionRequests
            .filter { $0.interval == nil && $0.executeAfter > date }
            .map(\.sessionID))
        let unexpiredIntervalIDs = Set(pendingDeletionRequests
            .filter { $0.interval != nil && $0.executeAfter > date }
            .map(\.id))
        undoableSessionDeletionIDs.formIntersection(unexpiredSessionIDs)
        undoableIntervalDeletionIDs.formIntersection(unexpiredIntervalIDs)
        isSessionDeletionUndoAvailable =
            !undoableSessionDeletionIDs.isEmpty || !undoableIntervalDeletionIDs.isEmpty
    }

    private func refreshRecentlyDeletedDeletionUndoAvailability(at date: Date) {
        let unexpiredSessionIDs = pendingRecentlyDeletedDeletionRequests
            .filter { $0.executeAfter > date }
            .reduce(into: Set<String>()) { $0.formUnion($1.sessionIDs) }
        undoableRecentlyDeletedSessionDeletionIDs.formIntersection(unexpiredSessionIDs)
    }

    private func resetRecentlyDeletedDeletionUndoWindow(
        in requests: [PendingRecentlyDeletedDeletionRequest],
        until deadline: Date,
        after now: Date
    ) -> [PendingRecentlyDeletedDeletionRequest] {
        requests.map { request in
            guard request.executeAfter > now,
                  !request.sessionIDs.isDisjoint(
                    with: undoableRecentlyDeletedSessionDeletionIDs
                  ) else {
                return request
            }
            var updatedRequest = request
            updatedRequest.executeAfter = deadline
            return updatedRequest
        }
    }

    func dismissDeletionStatus() {
        isDeletionStatusDismissed = true
        guard !isCommittingSessionDeletion else { return }

        let now = Date()
        var updatedRequests = pendingDeletionRequests
        for index in updatedRequests.indices {
            let request = updatedRequests[index]
            let isUndoable = request.interval == nil
                ? undoableSessionDeletionIDs.contains(request.sessionID)
                : undoableIntervalDeletionIDs.contains(request.id)
            if isUndoable {
                updatedRequests[index].executeAfter = now
            }
        }
        var updatedRecentlyDeletedRequests = pendingRecentlyDeletedDeletionRequests
        for index in updatedRecentlyDeletedRequests.indices
        where !updatedRecentlyDeletedRequests[index].sessionIDs
            .isDisjoint(with: undoableRecentlyDeletedSessionDeletionIDs) {
            updatedRecentlyDeletedRequests[index].executeAfter = now
        }
        do {
            try TimerPersistence.savePendingDeletionState(
                updatedRequests,
                recentlyDeletedRequests: updatedRecentlyDeletedRequests
            )
            pendingDeletionRequests = updatedRequests
            pendingRecentlyDeletedDeletionRequests = updatedRecentlyDeletedRequests
        } catch {
            errorMessage = "The deletion could not be started immediately: \(error.localizedDescription)"
            return
        }
        undoableSessionDeletionIDs.removeAll()
        undoableIntervalDeletionIDs.removeAll()
        undoableRecentlyDeletedSessionDeletionIDs.removeAll()
        isSessionDeletionUndoAvailable = false
        sessionDeletionTask?.cancel()
        sessionDeletionTask = nil
        recentlyDeletedDeletionTask?.cancel()
        recentlyDeletedDeletionTask = nil
        startSessionDeletionWorkerIfNeeded()
        startRecentlyDeletedDeletionWorkerIfNeeded()
        startRecentlyDeletedRestoreWorkerIfNeeded()
    }

    private func startSessionDeletionWorkerIfNeeded() {
        guard sessionDeletionWorkerTask == nil,
              recentlyDeletedDeletionWorkerTask == nil,
              recentlyDeletedRestoreWorkerTask == nil,
              !isCommittingSessionDeletion,
              !pendingDeletionRequests.isEmpty else { return }
        let now = Date()
        let readyRequests = pendingDeletionRequests.filter { $0.executeAfter <= now }
        expireDeletionUndo(for: readyRequests)
        guard googleUser != nil else {
            if let nextUndoDeadline = pendingDeletionRequests
                .map(\.executeAfter)
                .filter({ $0 > now })
                .min() {
                scheduleSessionDeletionWorker(at: nextUndoDeadline)
            }
            return
        }
        guard !readyRequests.isEmpty else {
            scheduleSessionDeletionWorker()
            return
        }
        sessionDeletionWorkerTask = Task { [weak self] in
            guard let self else { return }
            self.isCommittingSessionDeletion = true
            self.beginDeletionBackgroundTask()
            let sessionRequests = readyRequests.filter { $0.interval == nil }
            if !sessionRequests.isEmpty {
                let sessionIDs = Set(sessionRequests.map(\.sessionID))
                let didDelete = await self.deleteSessions(sessionIDs)
                for request in sessionRequests {
                    guard !Task.isCancelled else { break }
                    if didDelete {
                        self.removeCompletedDeletionRequest(request)
                    } else {
                        self.scheduleDeletionRetry(for: request)
                    }
                }
            }
            for request in readyRequests where request.interval != nil {
                guard !Task.isCancelled else { break }
                if await self.deleteSessionInterval(request) {
                    self.removeCompletedDeletionRequest(request)
                } else {
                    self.scheduleDeletionRetry(for: request)
                }
            }
            self.endDeletionBackgroundTask()
            self.isCommittingSessionDeletion = false
            self.sessionDeletionWorkerTask = nil
            self.startSessionDeletionWorkerIfNeeded()
            self.startRecentlyDeletedDeletionWorkerIfNeeded()
            self.startRecentlyDeletedRestoreWorkerIfNeeded()
        }
    }

    private func startRecentlyDeletedDeletionWorkerIfNeeded() {
        guard recentlyDeletedDeletionWorkerTask == nil,
              sessionDeletionWorkerTask == nil,
              recentlyDeletedRestoreWorkerTask == nil,
              !isCommittingSessionDeletion,
              !pendingRecentlyDeletedDeletionRequests.isEmpty else { return }
        let now = Date()
        let readyRequests = pendingRecentlyDeletedDeletionRequests.filter {
            $0.executeAfter <= now
        }
        refreshRecentlyDeletedDeletionUndoAvailability(at: now)
        guard googleUser != nil else {
            if let nextUndoDeadline = pendingRecentlyDeletedDeletionRequests
                .map(\.executeAfter)
                .filter({ $0 > now })
                .min() {
                scheduleRecentlyDeletedDeletionWorker(at: nextUndoDeadline)
            }
            return
        }
        guard !readyRequests.isEmpty else {
            scheduleRecentlyDeletedDeletionWorker()
            return
        }

        recentlyDeletedDeletionWorkerTask = Task { [weak self] in
            guard let self else { return }
            self.isCommittingSessionDeletion = true
            self.beginDeletionBackgroundTask()
            for request in readyRequests {
                guard !Task.isCancelled else { break }
                if await self.mutateRecentlyDeletedSessions(
                    request.sessionIDs,
                    action: "permanentlyDeleteDeletedSessions"
                ) {
                    self.removeCompletedRecentlyDeletedDeletionRequest(request)
                } else {
                    self.scheduleRecentlyDeletedDeletionRetry(for: request)
                }
            }
            self.endDeletionBackgroundTask()
            self.isCommittingSessionDeletion = false
            self.recentlyDeletedDeletionWorkerTask = nil
            self.startSessionDeletionWorkerIfNeeded()
            self.startRecentlyDeletedDeletionWorkerIfNeeded()
            self.startRecentlyDeletedRestoreWorkerIfNeeded()
        }
    }

    private func startRecentlyDeletedRestoreWorkerIfNeeded() {
        guard recentlyDeletedRestoreWorkerTask == nil,
              sessionDeletionWorkerTask == nil,
              recentlyDeletedDeletionWorkerTask == nil,
              !isCommittingSessionDeletion,
              !pendingRecentlyDeletedRestoreRequests.isEmpty else { return }
        let now = Date()
        refreshRestoreUndoAvailability(at: now)
        let readyRequests = pendingRecentlyDeletedRestoreRequests.filter {
            $0.executeAfter <= now
        }
        guard googleUser != nil else {
            scheduleRecentlyDeletedRestoreWorker(
                at: restoreUndoDeadline.flatMap { $0 > now ? $0 : nil }
            )
            return
        }
        guard !readyRequests.isEmpty else {
            let nextRequestDate = pendingRecentlyDeletedRestoreRequests
                .map(\.executeAfter)
                .filter { $0 > now }
                .min()
            let nextUndoDeadline = restoreUndoDeadline.flatMap {
                $0 > now ? $0 : nil
            }
            scheduleRecentlyDeletedRestoreWorker(
                at: [nextRequestDate, nextUndoDeadline].compactMap { $0 }.min()
            )
            return
        }

        recentlyDeletedRestoreWorkerTask = Task { [weak self] in
            guard let self else { return }
            self.isCommittingSessionDeletion = true
            self.beginDeletionBackgroundTask()
            for request in readyRequests {
                guard !Task.isCancelled else { break }
                self.isRestoringRecentlyDeleted = true
                let didRestore = await self.mutateRecentlyDeletedSessions(
                    request.sessionIDs,
                    action: "restoreDeletedSessions"
                )
                self.isRestoringRecentlyDeleted = false
                if didRestore {
                    self.removeCompletedRecentlyDeletedRestoreRequest(request)
                } else {
                    self.scheduleRecentlyDeletedRestoreRetry(for: request)
                }
            }
            self.endDeletionBackgroundTask()
            self.isCommittingSessionDeletion = false
            self.recentlyDeletedRestoreWorkerTask = nil
            self.startSessionDeletionWorkerIfNeeded()
            self.startRecentlyDeletedDeletionWorkerIfNeeded()
            self.startRecentlyDeletedRestoreWorkerIfNeeded()
        }
    }

    private func scheduleRecentlyDeletedRestoreWorker(at date: Date?) {
        recentlyDeletedRestoreTask?.cancel()
        recentlyDeletedRestoreTask = nil
        guard let date else { return }
        let delay = max(0, date.timeIntervalSinceNow)
        recentlyDeletedRestoreTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return
            }
            guard let self else { return }
            self.recentlyDeletedRestoreTask = nil
            self.startRecentlyDeletedRestoreWorkerIfNeeded()
        }
    }

    private func scheduleRecentlyDeletedDeletionWorker(at date: Date? = nil) {
        recentlyDeletedDeletionTask?.cancel()
        recentlyDeletedDeletionTask = nil
        guard !pendingRecentlyDeletedDeletionRequests.isEmpty else { return }
        let earliestDate = date ??
            (pendingRecentlyDeletedDeletionRequests.map(\.executeAfter).min() ?? Date())
        let delay = max(0, earliestDate.timeIntervalSinceNow)
        recentlyDeletedDeletionTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return
            }
            guard let self else { return }
            self.recentlyDeletedDeletionTask = nil
            self.startRecentlyDeletedDeletionWorkerIfNeeded()
        }
    }

    private func scheduleSessionDeletionWorker(at date: Date? = nil) {
        sessionDeletionTask?.cancel()
        sessionDeletionTask = nil
        guard !pendingDeletionRequests.isEmpty else { return }
        let earliestDate = date ?? (pendingDeletionRequests.map(\.executeAfter).min() ?? Date())
        let delay = max(0, earliestDate.timeIntervalSinceNow)
        sessionDeletionTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return
            }
            guard let self else { return }
            self.sessionDeletionTask = nil
            self.startSessionDeletionWorkerIfNeeded()
        }
    }

    private func restorePendingRecentlyDeletedDeletions() {
        do {
            pendingRecentlyDeletedDeletionRequests =
                try TimerPersistence.loadPendingRecentlyDeletedDeletions()
            pendingRecentlyDeletedSessionDeletionIDs =
                pendingRecentlyDeletedDeletionRequests.reduce(into: Set<String>()) {
                    $0.formUnion($1.sessionIDs)
                }
            undoableRecentlyDeletedSessionDeletionIDs =
                pendingRecentlyDeletedDeletionRequests
                    .filter { $0.executeAfter > Date() }
                    .reduce(into: Set<String>()) { $0.formUnion($1.sessionIDs) }
            scheduleRecentlyDeletedDeletionWorker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restorePendingRecentlyDeletedRestores() {
        do {
            pendingRecentlyDeletedRestoreRequests =
                try TimerPersistence.loadPendingRecentlyDeletedRestores()
            recentlyRestoredSessionIDs = pendingRecentlyDeletedRestoreRequests.reduce(
                into: Set<String>()
            ) {
                $0.formUnion($1.sessionIDs)
            }
            let existingSessionIDs = Set(sessions.map(\.id))
            let cachedSessions = recentlyDeletedSessions.filter {
                recentlyRestoredSessionIDs.contains($0.id) &&
                    !existingSessionIDs.contains($0.id)
            }
            if !cachedSessions.isEmpty {
                let updatedSessions = (sessions + cachedSessions).sorted {
                    $0.startedAt > $1.startedAt
                }
                try TimerPersistence.save(sessions: updatedSessions, activeSession: activeSession)
                sessions = updatedSessions
            }
            if let latestUndoableRequest = pendingRecentlyDeletedRestoreRequests
                .filter({ $0.undoDeadline > Date() })
                .max(by: { $0.undoDeadline < $1.undoDeadline }) {
                restoreStatusCount = latestUndoableRequest.sessionIDs.count
                restoreUndoSessionIDs = latestUndoableRequest.sessionIDs
                restoreUndoDeadline = latestUndoableRequest.undoDeadline
                isRestoreStatusDismissed = false
            }
            startRecentlyDeletedRestoreWorkerIfNeeded()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restorePendingDeletions() {
        do {
            pendingDeletionRequests = try TimerPersistence.loadPendingDeletions()
            pendingDeletionCount = pendingDeletionRequests.count
            pendingSessionDeletionIDs = Set(pendingDeletionRequests
                .filter { $0.interval == nil }
                .map(\.sessionID))
            pendingIntervalDeletionKeys = Set(pendingDeletionRequests.compactMap {
                $0.interval?.id
            })
            let undoableRequests = pendingDeletionRequests.filter { $0.executeAfter > Date() }
            undoableSessionDeletionIDs = Set(undoableRequests
                .filter { $0.interval == nil }
                .map(\.sessionID))
            undoableIntervalDeletionIDs = Set(undoableRequests
                .filter { $0.interval != nil }
                .map(\.id))
            isSessionDeletionUndoAvailable =
                !undoableSessionDeletionIDs.isEmpty || !undoableIntervalDeletionIDs.isEmpty
            scheduleSessionDeletionWorker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func persistDeletionRequests(_ requests: [PendingDeletionRequest]) throws {
        try TimerPersistence.savePendingDeletions(requests)
        pendingDeletionRequests = requests
        pendingDeletionCount = requests.count
    }

    private func expireDeletionUndo(for requests: [PendingDeletionRequest]) {
        for request in requests {
            if request.interval == nil {
                undoableSessionDeletionIDs.remove(request.sessionID)
            } else {
                undoableIntervalDeletionIDs.remove(request.id)
            }
        }
        isSessionDeletionUndoAvailable =
            !undoableSessionDeletionIDs.isEmpty || !undoableIntervalDeletionIDs.isEmpty
    }

    private func removeCompletedDeletionRequest(_ request: PendingDeletionRequest) {
        let remainingRequests = pendingDeletionRequests.filter { $0.id != request.id }
        do {
            try TimerPersistence.savePendingDeletions(remainingRequests)
        } catch {
            errorMessage = "The deletion completed, but its local retry record could not be cleared: \(error.localizedDescription)"
            scheduleDeletionRetry(for: request)
            return
        }
        pendingDeletionRequests = remainingRequests
        pendingDeletionCount = remainingRequests.count
        if let interval = request.interval {
            pendingIntervalDeletionKeys.remove(interval.id)
            undoableIntervalDeletionIDs.remove(request.id)
        } else {
            pendingSessionDeletionIDs.remove(request.sessionID)
            undoableSessionDeletionIDs.remove(request.sessionID)
        }
        isSessionDeletionUndoAvailable =
            !undoableSessionDeletionIDs.isEmpty || !undoableIntervalDeletionIDs.isEmpty
    }

    private func scheduleDeletionRetry(for request: PendingDeletionRequest) {
        var retryRequest = request
        retryRequest.attemptCount += 1
        let delay = min(300.0, pow(2.0, Double(min(retryRequest.attemptCount, 8))) * 5)
        retryRequest.executeAfter = Date().addingTimeInterval(delay)
        let updatedRequests = pendingDeletionRequests.map {
            $0.id == request.id ? retryRequest : $0
        }
        pendingDeletionRequests = updatedRequests
        do {
            try TimerPersistence.savePendingDeletions(updatedRequests)
        } catch {
            errorMessage = "The deletion failed and its retry time could not be saved: \(error.localizedDescription)"
        }
    }

    private func removeCompletedRecentlyDeletedDeletionRequest(
        _ request: PendingRecentlyDeletedDeletionRequest
    ) {
        let remainingRequests = pendingRecentlyDeletedDeletionRequests.filter {
            $0.id != request.id
        }
        do {
            try TimerPersistence.savePendingRecentlyDeletedDeletions(remainingRequests)
        } catch {
            errorMessage = "The deletion completed, but its local retry record could not be cleared: \(error.localizedDescription)"
            scheduleRecentlyDeletedDeletionRetry(for: request)
            return
        }
        pendingRecentlyDeletedDeletionRequests = remainingRequests
        pendingRecentlyDeletedSessionDeletionIDs.subtract(request.sessionIDs)
        undoableRecentlyDeletedSessionDeletionIDs.subtract(request.sessionIDs)
    }

    private func removeCompletedRecentlyDeletedRestoreRequest(
        _ request: PendingRecentlyDeletedRestoreRequest
    ) {
        let remainingRequests = pendingRecentlyDeletedRestoreRequests.filter {
            $0.id != request.id
        }
        do {
            try TimerPersistence.savePendingRecentlyDeletedRestores(remainingRequests)
        } catch {
            errorMessage = "The restore completed, but its local retry record could not be cleared: \(error.localizedDescription)"
            scheduleRecentlyDeletedRestoreRetry(for: request)
            return
        }
        pendingRecentlyDeletedRestoreRequests = remainingRequests
        recentlyRestoredSessionIDs.subtract(request.sessionIDs)
    }

    private func scheduleRecentlyDeletedRestoreRetry(
        for request: PendingRecentlyDeletedRestoreRequest
    ) {
        var retryRequest = request
        retryRequest.attemptCount += 1
        let delay = min(300.0, pow(2.0, Double(min(retryRequest.attemptCount, 8))) * 5)
        retryRequest.executeAfter = Date().addingTimeInterval(delay)
        let updatedRequests = pendingRecentlyDeletedRestoreRequests.map {
            $0.id == request.id ? retryRequest : $0
        }
        pendingRecentlyDeletedRestoreRequests = updatedRequests
        do {
            try TimerPersistence.savePendingRecentlyDeletedRestores(updatedRequests)
        } catch {
            errorMessage = "The restore failed and its retry time could not be saved: \(error.localizedDescription)"
        }
    }

    private func scheduleRecentlyDeletedDeletionRetry(
        for request: PendingRecentlyDeletedDeletionRequest
    ) {
        var retryRequest = request
        retryRequest.attemptCount += 1
        let delay = min(300.0, pow(2.0, Double(min(retryRequest.attemptCount, 8))) * 5)
        retryRequest.executeAfter = Date().addingTimeInterval(delay)
        let updatedRequests = pendingRecentlyDeletedDeletionRequests.map {
            $0.id == request.id ? retryRequest : $0
        }
        pendingRecentlyDeletedDeletionRequests = updatedRequests
        do {
            try TimerPersistence.savePendingRecentlyDeletedDeletions(updatedRequests)
        } catch {
            errorMessage = "The deletion failed and its retry time could not be saved: \(error.localizedDescription)"
        }
    }

    private func beginDeletionBackgroundTask() {
        guard deletionBackgroundTask == .invalid else { return }
        deletionBackgroundTask = UIApplication.shared.beginBackgroundTask(
            withName: "Sync tracker deletions"
        ) { [weak self] in
            Task { @MainActor [weak self] in
                self?.endDeletionBackgroundTask()
            }
        }
    }

    private func endDeletionBackgroundTask() {
        guard deletionBackgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(deletionBackgroundTask)
        deletionBackgroundTask = .invalid
    }

    func deleteSessions(_ sessionIDs: Set<String>) async -> Bool {
        guard !sessionIDs.isEmpty else { return true }
        while isSyncing {
            await withCheckedContinuation { continuation in
                syncCompletionWaiters.append(continuation)
            }
        }
        guard sessionIDs.allSatisfy({ id in
            sessions.first(where: { $0.id == id }).map { $0.endedAt != nil } ?? true
        }) else {
            errorMessage = "Only completed sessions can be deleted. Refresh the session list and try again."
            return false
        }

        isSyncing = true
        defer { finishSyncOperation() }

        let previousSessions = sessions
        let previousSleepRecords = sleepRecords
        let remainingSessions = sessions.filter { !sessionIDs.contains($0.id) }
        let remainingSleepRecords = sleepRecords.filter { record in
            guard let sessionID = record.sessionId else { return true }
            return !sessionIDs.contains(sessionID)
        }
        var didDeleteRemotely = false

        do {
            try TimerPersistence.save(
                sessions: remainingSessions,
                activeSession: activeSession
            )
            sessions = remainingSessions
            sleepRecords = remainingSleepRecords

            let idToken = try await freshIDToken()
            let result: DeletedSessionsResult = try await syncClient.request(
                action: "deleteCompletedSessions",
                parameters: [sessionIDs.sorted()],
                idToken: idToken
            )
            let alreadyAbsentCount = result.alreadyAbsentCount ?? 0
            guard result.deletedCount == sessionIDs.count,
                  alreadyAbsentCount >= 0,
                  alreadyAbsentCount <= sessionIDs.count else {
                throw GoogleAppsScriptClientError.rejected(
                    "Google Sheets returned an incomplete deletion result. Refresh the session list and try again."
                )
            }
            didDeleteRemotely = true

            for action in try TimerPersistence.loadPendingActions()
            where sessionIDs.contains(action.sessionID) {
                try TimerPersistence.removePendingAction(id: action.id)
            }
            if alreadyAbsentCount > 0 {
                syncMessage = "Deletion sync completed. \(alreadyAbsentCount) stale request\(alreadyAbsentCount == 1 ? "" : "s") cleared because those sessions were already absent from your Google Sheet."
            } else {
                syncMessage = "Session\(sessionIDs.count == 1 ? "" : "s") deleted from your Google Sheet."
            }
            await reloadRecentlyDeletedSessions()
            return true
        } catch {
            if didDeleteRemotely {
                errorMessage = "Sessions were deleted from Google Sheets, but local cleanup failed: \(error.localizedDescription)"
                return false
            }
            do {
                try TimerPersistence.save(
                    sessions: previousSessions,
                    activeSession: activeSession
                )
                sessions = previousSessions
                sleepRecords = previousSleepRecords
            } catch let restoreError {
                errorMessage = "Deletion failed and local sessions could not be restored: \(restoreError.localizedDescription)"
                return false
            }
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func deleteSessionInterval(_ request: PendingDeletionRequest) async -> Bool {
        guard let interval = request.interval else { return false }
        while isSyncing {
            await withCheckedContinuation { continuation in
                syncCompletionWaiters.append(continuation)
            }
        }
        guard sessions.first(where: { $0.id == interval.sessionID }).map({ $0.endedAt != nil }) ?? true else {
            errorMessage = "Only completed activity intervals can be deleted. Refresh the timeline and try again."
            return false
        }

        isSyncing = true
        defer { finishSyncOperation() }

        do {
            let idToken = try await freshIDToken()
            let result: DeletedSessionIntervalResult = try await syncClient.request(
                action: "deleteCompletedSessionInterval",
                parameters: [
                    interval.sessionID,
                    iso8601(interval.start),
                    iso8601(interval.end)
                ],
                idToken: idToken
            )
            guard result.deleted else {
                throw GoogleAppsScriptClientError.invalidResponse
            }

            var updatedSessions = sessions.filter { $0.id != interval.sessionID }
            if let cloudSession = result.session {
                let updatedSession = try makeTrackedSession(from: cloudSession)
                if let index = updatedSessions.firstIndex(where: { $0.id == updatedSession.id }) {
                    updatedSessions[index] = updatedSession
                } else {
                    updatedSessions.append(updatedSession)
                }
                if updatedSession.category.caseInsensitiveCompare(
                    ActivityCategory.sleep.rawValue
                ) == .orderedSame {
                    let cloudData: CloudTimerData = try await syncClient.request(
                        action: "getTimerAppData",
                        idToken: idToken
                    )
                    sleepRecords = cloudData.sleepRecords
                }
            } else {
                for action in try TimerPersistence.loadPendingActions()
                where action.sessionID == interval.sessionID {
                    try TimerPersistence.removePendingAction(id: action.id)
                }
                sleepRecords.removeAll { $0.sessionId == interval.sessionID }
            }
            try TimerPersistence.save(sessions: updatedSessions, activeSession: activeSession)
            sessions = updatedSessions
            syncMessage = "Activity interval deleted from your Google Sheet."
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func togglePause(
        at date: Date = Date(),
        synchronizeAfter: Bool = true,
        preserveAlarm: Bool = false
    ) async {
        if !preserveAlarm {
            alarmNotificationGeneration = UUID()
        }
        guard let session = activeSession,
              let sessionID = UUID(uuidString: session.id) else {
            errorMessage = "There is no running timer to pause or resume."
            return
        }

        do {
            let result = try await TimerActivityController.togglePause(
                sessionID: sessionID,
                activity: liveActivity,
                at: date,
                preserveAlarm: preserveAlarm
            )
            activeSession = result.session
            if activeSession?.isPaused == true && !preserveAlarm {
                TimerAlarmService.shared.stopAlert(cancelScheduledAlarm: false)
            }
            if let message = result.notificationResult.noticeMessage {
                errorMessage = message
            }
            if activeSession?.isPaused == false && !preserveAlarm,
               let activeSession {
                scheduleEstimateNotification(for: activeSession)
            }
            if synchronizeAfter {
                await synchronize()
            } else {
                Task { await self.synchronize() }
            }
        } catch {
            refreshFromPersistence()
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
               activity.attributes.sessionID == nil ||
                sessionIDsMatch(activity.attributes.sessionID, savedSession.id) {
                activeSession = savedSession
                return
            }

            let state = activity.content.state
            let activitySessionID = activity.attributes.sessionID?.uuidString
            let initialEstimate = activitySessionID.flatMap { sessionID in
                sessions.first { $0.id == sessionID }?.initialEstimatedDurationSeconds
            }
            let reconstructedSession = TrackedSession(
                id: activitySessionID ?? UUID().uuidString,
                taskID: activity.attributes.taskID,
                activity: activity.attributes.activity,
                details: activitySessionID.flatMap { sessionID in
                    sessions.first { $0.id == sessionID }?.details
                },
                category: activity.attributes.category,
                startedAt: activity.attributes.startedAt,
                timerMode: state.timerDurationSeconds == nil ? .stopwatch : .timer,
                estimatedDurationSeconds: state.timerDurationSeconds.map { Int($0) },
                initialEstimatedDurationSeconds: initialEstimate,
                elapsedBeforePause: state.elapsedBeforePause,
                lastResumedAt: state.isPaused
                    ? nil
                    : (state.segmentStartedAt ?? activity.attributes.startedAt),
                pausedAt: state.isPaused ? Date() : nil
            )
            activeSession = reconstructedSession
            try TimerPersistence.saveActiveSession(reconstructedSession)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func synchronize() async {
        guard !isSyncing else {
            syncRequestedWhileSyncing = true
            return
        }
        guard googleUser != nil else {
            syncMessage = "Sign in with Google to sync your sessions."
            return
        }

        isSyncing = true
        syncMessage = "Syncing with your Google Sheet…"
        defer { finishSyncOperation() }

        do {
            let idToken = try await freshIDToken()
            let syncRevision = TimerPersistence.loadSyncRevision()
            var requestedSessionIDs = Set(
                try TimerPersistence.loadPendingActions().map(\.sessionID)
            )
            requestedSessionIDs.formUnion(recentlyRestoredSessionIDs)
            if let activeSession {
                requestedSessionIDs.insert(activeSession.id)
            }
            let syncParameters: [Any] = [
                syncRevision.map { $0 as Any } ?? NSNull(),
                requestedSessionIDs.sorted()
            ]
            var cloudData: CloudTimerData
            if syncRevision == nil {
                cloudData = try await syncClient.request(
                    action: "getTimerAppBootstrap",
                    parameters: [requestedSessionIDs.sorted()],
                    idToken: idToken
                )
            } else {
                cloudData = try await syncClient.request(
                    action: "getTimerAppData",
                    parameters: syncParameters + [false],
                    idToken: idToken
                )
            }

            var deferredSessionIDs = Set<String>()
            if let localActive = activeSession {
                let matchingRemote = cloudData.sessions.first { $0.id == localActive.id }
                if matchingRemote?.status == "Completed" {
                    guard let matchingCompleted = matchingRemote else {
                        throw GoogleAppsScriptClientError.invalidResponse
                    }
                    let completed = try makeTrackedSession(from: matchingCompleted)
                    await endLiveActivity(for: completed)
                    sessions.removeAll { $0.id == completed.id }
                    sessions.insert(completed, at: 0)
                    activeSession = nil
                } else if matchingRemote == nil && cloudData.activeSession == nil {
                    do {
                        let startedSession = try await sendStart(
                            for: localActive,
                            idToken: idToken
                        )
                        merge(startedSession, into: &cloudData)
                    } catch {
                        guard isConcurrentSessionConflict(error) else { throw error }
                        deferredSessionIDs.insert(localActive.id)
                    }
                }
            }

            if cloudData.isFullSnapshot {
                for importedSession in try await importLocalCompletedSessions(
                    from: cloudData,
                    idToken: idToken
                ) {
                    merge(importedSession, into: &cloudData)
                }
            }
            try discardPendingActionsForCompletedSessions(in: cloudData)
            let pendingActionResult = try await processPendingActions(
                idToken: idToken,
                cloudData: cloudData,
                deferredSessionIDs: deferredSessionIDs
            )
            for updatedSession in pendingActionResult.updatedSessions {
                merge(updatedSession, into: &cloudData)
            }

            if let localActive = activeSession,
               let remoteSession = cloudData.sessions.first(where: { $0.id == localActive.id }) {
                let reconciledSession = try await reconcilePauseState(
                    local: localActive,
                    remote: remoteSession,
                    idToken: idToken
                )
                merge(reconciledSession, into: &cloudData)
            }

            let cloudSessions: [TrackedSession]
            if cloudData.isFullSnapshot {
                var loadedCloudSessions = try cloudData.sessions.map { try makeTrackedSession(from: $0) }
                let loadedCloudSessionIDs = Set(loadedCloudSessions.map(\.id))
                let pendingRestoredSessions = sessions.filter {
                    recentlyRestoredSessionIDs.contains($0.id) &&
                        !loadedCloudSessionIDs.contains($0.id)
                }
                loadedCloudSessions.append(contentsOf: pendingRestoredSessions)
                if let localActive = activeSession,
                   let remoteActive = cloudData.activeSession,
                   remoteActive.id != localActive.id {
                    loadedCloudSessions.removeAll { $0.id == remoteActive.id }
                }
                cloudSessions = loadedCloudSessions
            } else {
                var sessionsByID: [String: TrackedSession] = [:]
                for session in sessions {
                    sessionsByID[session.id] = session
                }
                for sessionID in cloudData.deletedSessionIDs
                where !recentlyRestoredSessionIDs.contains(sessionID) {
                    sessionsByID.removeValue(forKey: sessionID)
                }
                for cloudSession in cloudData.sessions {
                    sessionsByID[cloudSession.id] = try makeTrackedSession(from: cloudSession)
                }
                if let localActive = activeSession,
                   let remoteActive = cloudData.activeSession,
                   remoteActive.id != localActive.id {
                    sessionsByID.removeValue(forKey: remoteActive.id)
                }
                cloudSessions = sessionsByID.values.sorted {
                    if $0.startedAt != $1.startedAt {
                        return $0.startedAt > $1.startedAt
                    }
                    return $0.id < $1.id
                }
            }
            let sessionsChanged = sessions != cloudSessions
            if sessionsChanged {
                sessions = cloudSessions
            }
            let localPausedSession = activeSession.flatMap { $0.isPaused ? $0 : nil }
            let remotePausedSession = localPausedSession.flatMap { local in
                cloudData.sessions.first { $0.id == local.id && $0.status == "Paused" }
            }
            let updatedActiveSession: TrackedSession?
            if let remotePausedSession {
                updatedActiveSession = try makeTrackedSession(from: remotePausedSession)
            } else if let localActive = activeSession,
                      let remoteActive = cloudData.activeSession,
                      remoteActive.id != localActive.id {
                updatedActiveSession = localActive
            } else {
                updatedActiveSession = try cloudData.activeSession.map {
                    try makeTrackedSession(from: $0)
                }
            }
            let activeSessionChanged = activeSession != updatedActiveSession
            if activeSessionChanged {
                activeSession = updatedActiveSession
            }
            let updatedCategories = ActivityCategory.orderedNames(from: cloudData.categories)
            if categories != updatedCategories {
                categories = updatedCategories
            }
            let updatedProductiveCategories = cloudData.productiveCategories.isEmpty
                ? ["Business", "Studies"]
                : cloudData.productiveCategories
            if productiveCategories != updatedProductiveCategories {
                productiveCategories = updatedProductiveCategories
            }
            let updatedUnproductiveCategories = cloudData.unproductiveCategories.isEmpty
                ? ["Entertainment"]
                : cloudData.unproductiveCategories
            if unproductiveCategories != updatedUnproductiveCategories {
                unproductiveCategories = updatedUnproductiveCategories
            }
            let updatedPersonalCategories = cloudData.personalCategories.isEmpty
                ? ["Personal", "Family", "Other"]
                : cloudData.personalCategories
            if personalCategories != updatedPersonalCategories {
                personalCategories = updatedPersonalCategories
            }

            if let nextOffset = cloudData.nextSessionOffset {
                let historyIsAlreadyCached = cloudData.sessionHistoryTotalCount.map {
                    sessions.count >= $0
                } ?? false
                sessionHistoryNextOffset = historyIsAlreadyCached ? nil : nextOffset
                TimerPersistence.saveSessionHistoryOffset(sessionHistoryNextOffset)
            } else if cloudData.isFullSnapshot ||
                        cloudData.sessionHistoryTotalCount != nil {
                sessionHistoryNextOffset = nil
                TimerPersistence.saveSessionHistoryOffset(nil)
            }
            if cloudData.includesSleepRecords {
                if sleepRecords != cloudData.sleepRecords {
                    sleepRecords = cloudData.sleepRecords
                }
                hasLoadedSleepHistory = true
                sleepHistoryNextOffset = cloudData.nextSleepOffset
                TimerCloudCache.saveSleepHistory(cloudData.sleepRecords)
            }
            if !cloudData.recentlyDeletedSessions.isEmpty ||
                cloudData.recentlyDeletedTotalCount != nil {
                let deletedSessions = try cloudData.recentlyDeletedSessions.map { cloudSession in
                    (
                        session: try makeTrackedSession(from: cloudSession),
                        deletedAt: cloudSession.backedUpAt.flatMap { parseISO8601($0) }
                    )
                }
                recentlyDeletedSessions = deletedSessions.map(\.session)
                recentlyDeletedAtBySessionID = Dictionary(
                    uniqueKeysWithValues: deletedSessions.compactMap { record in
                        record.deletedAt.map { (record.session.id, $0) }
                    }
                )
                recentlyDeletedTotalCount = cloudData.recentlyDeletedTotalCount ?? deletedSessions.count
                recentlyDeletedNextOffset = cloudData.recentlyDeletedNextOffset
                hasLoadedRecentlyDeletedPage = true
                TimerCloudCache.saveRecentlyDeleted(cloudData.recentlyDeletedSessions)
            }

            if let activeSession {
                if !sessionIDsMatch(activeLiveActivity?.attributes.sessionID, activeSession.id) {
                    startLiveActivity(for: activeSession)
                }
            } else {
                await endAnyLiveActivity()
            }

            if sessionsChanged || activeSessionChanged {
                try TimerPersistence.save(sessions: sessions, activeSession: activeSession)
            }
            if let syncRevision = cloudData.syncRevision {
                TimerPersistence.saveSyncRevision(syncRevision)
            }
            var syncMessages = ["Synced with your Google Sheet."]
            if !pendingActionResult.deletedSessionIDs.isEmpty {
                syncMessages.append(
                    "Cleared pending timer changes for \(pendingActionResult.deletedSessionIDs.count) session(s) already in Recently Deleted."
                )
            }
            if !pendingActionResult.orphanedSessionIDs.isEmpty {
                syncMessages.append(
                    "Cleared stale timer changes for \(pendingActionResult.orphanedSessionIDs.count) session(s) because their session data was missing both on this device and in your Google Sheet."
                )
            }
            if !pendingActionResult.deferredSessionIDs.isEmpty {
                syncMessages.append(
                    "Sync continuing: changes for \(pendingActionResult.deferredSessionIDs.count) session(s) are waiting for their session state to be reconciled."
                )
            }
            syncMessage = syncMessages.joined(separator: " ")
        } catch {
            syncMessage = syncFailureMessage(for: error)
        }
    }

    private func finishSyncOperation() {
        isSyncing = false
        let waiters = syncCompletionWaiters
        syncCompletionWaiters.removeAll()
        waiters.forEach { $0.resume() }

        guard syncRequestedWhileSyncing else { return }

        syncRequestedWhileSyncing = false
        Task { await synchronize() }
    }

    private func syncFailureMessage(for error: Error) -> String {
        let details = error.localizedDescription
        if details.localizedCaseInsensitiveContains("userinfo.email") ||
            details.localizedCaseInsensitiveContains("Session.getEffectiveUser") {
            return "One-time setup needed: run authorizeTrackerOwnerEmailAccess in Apps Script, then tap Sync now."
        }
        if isConcurrentSessionConflict(error) {
            return "Sync continuing: other completed changes are synced separately. This running timer will sync when it is stopped."
        }
        return "Sync failed: \(details)"
    }

    private func isMissingSessionError(_ error: Error) -> Bool {
        error.localizedDescription.localizedCaseInsensitiveContains(
            "The requested session was not found."
        )
    }

    private func isConcurrentSessionConflict(_ error: Error) -> Bool {
        let details = error.localizedDescription
        return details.localizedCaseInsensitiveContains(
            "Another session is active in your Google Sheet."
        ) ||
            details.localizedCaseInsensitiveContains("A session is already running.") ||
            details.localizedCaseInsensitiveContains("Pause it before starting another.") ||
            details.localizedCaseInsensitiveContains(
                "Pause or stop the running activity before resuming this session."
            )
    }

    private func syncActiveSessionDuration() async {
        guard isAppForeground,
              !isSyncing,
              !isActiveDurationSyncing,
              let session = activeSession,
              !session.isPaused,
              googleUser != nil else {
            return
        }

        isActiveDurationSyncing = true
        defer { isActiveDurationSyncing = false }

        do {
            let idToken = try await freshIDToken()
            let cloudSession: CloudSession = try await syncClient.request(
                action: "refreshActiveSessionDuration",
                idToken: idToken
            )
            guard cloudSession.id == session.id else {
                syncMessage = [
                    "Another session is running in your Google Sheet;",
                    "its duration was refreshed, and this device's timer was left unchanged."
                ].joined(separator: " ")
                return
            }
            if cloudSession.status != "Active" {
                await synchronize()
                return
            }
            syncMessage = "Synced with your Google Sheet."
        } catch {
            if error.localizedDescription == "The active session could not be found." {
                await synchronize()
            } else {
                syncMessage = syncFailureMessage(for: error)
            }
        }
    }

    private func restoreGoogleSignIn() {
        GIDSignIn.sharedInstance.restorePreviousSignIn { [weak self] user, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let error {
                    self.errorMessage = "Google sign-in could not be restored: \(error.localizedDescription)"
                    return
                }
                guard let user else { return }
                self.setGoogleUser(user)
                await self.synchronize()
            }
        }
    }

    private func setGoogleUser(_ user: GIDGoogleUser) {
        googleUser = user
        accountEmail = user.profile?.email
        syncMessage = "Signed in. Syncing your sessions…"
        startSessionDeletionWorkerIfNeeded()
        startRecentlyDeletedDeletionWorkerIfNeeded()
        startRecentlyDeletedRestoreWorkerIfNeeded()
    }

    private func freshIDToken() async throws -> String {
        guard let googleUser else {
            throw GoogleAppsScriptClientError.rejected("Sign in with Google to sync your sessions.")
        }
        return try await withCheckedThrowingContinuation { continuation in
            googleUser.refreshTokensIfNeeded { user, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let token = user?.idToken?.tokenString {
                    continuation.resume(returning: token)
                } else {
                    continuation.resume(throwing: GoogleAppsScriptClientError.rejected(
                        "Google did not provide a valid sign-in token. Sign in again."
                    ))
                }
            }
        }
    }

    private func processPendingActions(
        idToken: String,
        cloudData: CloudTimerData,
        deferredSessionIDs initialDeferredSessionIDs: Set<String>
    ) async throws -> (
        updatedSessions: [CloudSession],
        deletedSessionIDs: Set<String>,
        orphanedSessionIDs: Set<String>,
        deferredSessionIDs: Set<String>
    ) {
        var updatedSessions: [CloudSession] = []
        var deletedSessionIDs = Set<String>()
        var orphanedSessionIDs = Set<String>()
        var deferredSessionIDs = initialDeferredSessionIDs
        var recoveredCompletedSessionIDs = Set<String>()
        var remoteSessionIDs = Set(cloudData.sessions.map(\.id))
        if let activeSessionID = cloudData.activeSession?.id {
            remoteSessionIDs.insert(activeSessionID)
        }
        var deletedBackupSessionIDs: Set<String>?
        let pendingActions = try TimerPersistence.loadPendingActions()
        if let remoteActive = cloudData.activeSession {
            for action in pendingActions
            where action.type == .start &&
                action.sessionID != remoteActive.id &&
                !remoteSessionIDs.contains(action.sessionID) {
                if let session = findLocalSession(id: action.sessionID),
                   session.endedAt != nil {
                    continue
                }
                deferredSessionIDs.insert(action.sessionID)
            }
        }

        for action in pendingActions {
            if deletedSessionIDs.contains(action.sessionID) ||
                orphanedSessionIDs.contains(action.sessionID) ||
                recoveredCompletedSessionIDs.contains(action.sessionID) {
                try TimerPersistence.removePendingAction(id: action.id)
                continue
            }
            if deferredSessionIDs.contains(action.sessionID) {
                continue
            }

            let localSession = findLocalSession(id: action.sessionID)
            if !remoteSessionIDs.contains(action.sessionID),
               action.type != .start || localSession?.endedAt != nil {
                if cloudData.deletedSessionIDs.contains(action.sessionID) {
                    deletedSessionIDs.insert(action.sessionID)
                    try TimerPersistence.removePendingAction(id: action.id)
                    continue
                }
                if deletedBackupSessionIDs == nil {
                    let deletedData: DeletedSessionsData = try await syncClient.request(
                        action: "getDeletedSessions",
                        idToken: idToken
                    )
                    deletedBackupSessionIDs = Set(deletedData.sessions.map(\.id))
                }
                if deletedBackupSessionIDs?.contains(action.sessionID) == true {
                    deletedSessionIDs.insert(action.sessionID)
                    try TimerPersistence.removePendingAction(id: action.id)
                    continue
                }
                if let session = localSession, session.endedAt != nil {
                    let importedSession = try await importCompletedSession(
                        session,
                        idToken: idToken
                    )
                    updatedSessions.append(importedSession)
                    remoteSessionIDs.insert(session.id)
                    recoveredCompletedSessionIDs.insert(session.id)
                    try TimerPersistence.removePendingAction(id: action.id)
                    continue
                }
                guard let session = localSession else {
                    if action.type == .start {
                        continue
                    }
                    orphanedSessionIDs.insert(action.sessionID)
                    try TimerPersistence.removePendingAction(id: action.id)
                    continue
                }
                guard action.type != .start else { continue }
                if let remoteActive = cloudData.activeSession,
                   remoteActive.id != action.sessionID {
                    deferredSessionIDs.insert(action.sessionID)
                    continue
                }
                let startedSession: CloudSession
                do {
                    startedSession = try await sendStart(for: session, idToken: idToken)
                } catch {
                    guard isMissingSessionError(error) ||
                        isConcurrentSessionConflict(error) else {
                        throw error
                    }
                    deferredSessionIDs.insert(action.sessionID)
                    continue
                }
                updatedSessions.append(startedSession)
                remoteSessionIDs.insert(session.id)
            }

            do {
                switch action.type {
                case .start:
                    if let remoteActive = cloudData.activeSession,
                       remoteActive.id != action.sessionID {
                        if !remoteSessionIDs.contains(action.sessionID) {
                            deferredSessionIDs.insert(action.sessionID)
                        }
                        continue
                    }
                    if let session = findLocalSession(id: action.sessionID) {
                        if session.endedAt != nil {
                            continue
                        }
                        let startedSession = try await sendStart(
                            for: session,
                            idToken: idToken
                        )
                        updatedSessions.append(startedSession)
                        remoteSessionIDs.insert(session.id)
                        break
                    }
                    if remoteSessionIDs.contains(action.sessionID) {
                        try TimerPersistence.removePendingAction(id: action.id)
                        continue
                    }
                    if deletedBackupSessionIDs == nil {
                        let deletedData: DeletedSessionsData = try await syncClient.request(
                            action: "getDeletedSessions",
                            idToken: idToken
                        )
                        deletedBackupSessionIDs = Set(deletedData.sessions.map(\.id))
                    }
                    if deletedBackupSessionIDs?.contains(action.sessionID) == true {
                        deletedSessionIDs.insert(action.sessionID)
                        try TimerPersistence.removePendingAction(id: action.id)
                        continue
                    }
                    if let session = action.sessionSnapshot {
                        guard session.id == action.sessionID else {
                            throw GoogleAppsScriptClientError.rejected(
                                "A saved timer start contains a mismatched session record."
                            )
                        }
                        if session.endedAt != nil {
                            continue
                        }
                        let startedSession = try await sendStart(
                            for: session,
                            idToken: idToken
                        )
                        updatedSessions.append(startedSession)
                        remoteSessionIDs.insert(session.id)
                        break
                    }
                    orphanedSessionIDs.insert(action.sessionID)
                    try TimerPersistence.removePendingAction(id: action.id)
                    continue
                case .pause:
                    updatedSessions.append(
                        try await syncClient.request(
                            action: "pauseSession",
                            parameters: [action.sessionID, iso8601(action.timestamp)],
                            idToken: idToken
                        )
                    )
                case .resume:
                    updatedSessions.append(
                        try await syncClient.request(
                            action: "resumeSession",
                            parameters: [action.sessionID, iso8601(action.timestamp)],
                            idToken: idToken
                        )
                    )
                case .stop:
                    updatedSessions.append(
                        try await syncClient.request(
                            action: "stopSession",
                            parameters: [action.sessionID, iso8601(action.timestamp)],
                            idToken: idToken
                        )
                    )
                case .updateEstimate:
                    guard let estimatedDurationSeconds = action.estimatedDurationSeconds else {
                        throw GoogleAppsScriptClientError.rejected(
                            "A saved estimate change is missing its duration."
                        )
                    }
                    updatedSessions.append(
                        try await syncClient.request(
                            action: "updateSessionEstimate",
                            parameters: [action.sessionID, estimatedDurationSeconds],
                            idToken: idToken
                        )
                    )
                case .updateInterruption:
                    guard let interruptionSeconds = action.interruptionSeconds else {
                        throw GoogleAppsScriptClientError.rejected(
                            "A saved interruption change is missing its duration."
                        )
                    }
                    updatedSessions.append(
                        try await syncClient.request(
                            action: "updateSessionInterruption",
                            parameters: [action.sessionID, interruptionSeconds],
                            idToken: idToken
                        )
                    )
                }
            } catch {
                guard isMissingSessionError(error) ||
                    isConcurrentSessionConflict(error) else {
                    throw error
                }
                deferredSessionIDs.insert(action.sessionID)
                continue
            }
            try TimerPersistence.removePendingAction(id: action.id)
        }
        return (
            updatedSessions,
            deletedSessionIDs,
            orphanedSessionIDs,
            deferredSessionIDs
        )
    }

    private func discardPendingActionsForCompletedSessions(in cloudData: CloudTimerData) throws {
        let completedIDs = Set(cloudData.sessions
            .filter { $0.status == "Completed" }
            .map(\.id))
        for action in try TimerPersistence.loadPendingActions()
        where completedIDs.contains(action.sessionID) &&
            action.type != .updateEstimate &&
            action.type != .updateInterruption {
            try TimerPersistence.removePendingAction(id: action.id)
        }
    }

    private func sendStart(
        for session: TrackedSession,
        idToken: String
    ) async throws -> CloudSession {
        let payload: [String: Any] = [
            "sessionId": session.id,
            "taskId": session.taskIdentifier,
            "activity": session.activity,
            "details": session.details.map { $0 as Any } ?? NSNull(),
            "category": session.category,
            "timerMode": session.timerMode.rawValue,
            "estimatedDurationMinutes": session.estimatedDurationMinutes.map { $0 as Any } ?? NSNull(),
            "estimatedDurationSeconds": session.estimatedDurationSeconds.map { $0 as Any } ?? NSNull(),
            "initialEstimatedDurationSeconds": session.initialEstimatedDurationSeconds.map { $0 as Any } ?? NSNull(),
            "sessionEstimateChangeCount": session.sessionEstimateChangeCount,
            "startTime": iso8601(session.startedAt)
        ]
        let result: CloudSession = try await syncClient.request(
            action: "startSession",
            parameters: [payload],
            idToken: idToken
        )
        guard result.status == "Active" || result.status == "Paused" else {
            throw GoogleAppsScriptClientError.rejected(
                "The matching cloud session is already completed."
            )
        }
        return result
    }

    private func importLocalCompletedSessions(
        from cloudData: CloudTimerData,
        idToken: String
    ) async throws -> [CloudSession] {
        var importedSessions: [CloudSession] = []
        for session in sessions
        where session.endedAt != nil &&
            !recentlyRestoredSessionIDs.contains(session.id) {
            let remote = cloudData.sessions.first(where: { $0.id == session.id })
            if let remote {
                if remote.status == "Active" || remote.status == "Paused" {
                    importedSessions.append(
                        try await syncClient.request(
                            action: "stopSession",
                            parameters: [session.id, iso8601(session.endedAt!)],
                            idToken: idToken
                        )
                    )
                }
                continue
            }

            importedSessions.append(
                try await importCompletedSession(session, idToken: idToken)
            )
        }
        return importedSessions
    }

    private func importCompletedSession(
        _ session: TrackedSession,
        idToken: String
    ) async throws -> CloudSession {
        guard let endedAt = session.endedAt else {
            throw GoogleAppsScriptClientError.rejected(
                "A completed session is missing its end time."
            )
        }
        var payload: [String: Any] = [
            "sessionId": session.id,
            "taskId": session.taskIdentifier,
            "activity": session.activity,
            "details": session.details.map { $0 as Any } ?? NSNull(),
            "category": session.category,
            "timerMode": session.timerMode.rawValue,
            "estimatedDurationMinutes": session.estimatedDurationMinutes.map { $0 as Any } ?? NSNull(),
            "estimatedDurationSeconds": session.estimatedDurationSeconds.map { $0 as Any } ?? NSNull(),
            "initialEstimatedDurationSeconds": session.initialEstimatedDurationSeconds.map { $0 as Any } ?? NSNull(),
            "sessionEstimateChangeCount": session.sessionEstimateChangeCount,
            "startTime": iso8601(session.startedAt),
            "endTime": iso8601(endedAt),
            "interruptionParentSessionID": session.interruptionParentSessionID.map {
                $0 as Any
            } ?? NSNull(),
            "durationMinutes": session.duration / 60,
            "segmentsDurationMinutes": session.segments.isEmpty
                ? session.duration / 60
                : session.segments.reduce(0.0) { total, segment in
                    let end = segment.endedAt ?? endedAt
                    return total + max(0, end.timeIntervalSince(segment.startedAt)) / 60
                }
        ]
        if let interruptionOverrideSeconds = session.interruptionOverrideSeconds {
            payload["interruptionOverrideSeconds"] = interruptionOverrideSeconds
        }
        if !session.segments.isEmpty {
            payload["segments"] = session.segments.map { segment -> [String: Any] in
                var value: [String: Any] = ["startTime": iso8601(segment.startedAt)]
                if let segmentEnd = segment.endedAt {
                    value["endTime"] = iso8601(segmentEnd)
                } else {
                    value["endTime"] = NSNull()
                }
                return value
            }
        }
        return try await syncClient.request(
            action: "importCompletedSession",
            parameters: [payload],
            idToken: idToken
        )
    }

    private func reconcilePauseState(
        local: TrackedSession,
        remote: CloudSession,
        idToken: String
    ) async throws -> CloudSession {
        if local.isPaused && remote.status == "Active" {
            return try await syncClient.request(
                action: "pauseSession",
                parameters: [local.id, iso8601(local.pausedAt ?? Date())],
                idToken: idToken
            )
        } else if !local.isPaused && remote.status == "Paused" {
            return try await syncClient.request(
                action: "resumeSession",
                parameters: [local.id, iso8601(local.lastResumedAt ?? Date())],
                idToken: idToken
            )
        }
        return remote
    }

    private func merge(_ session: CloudSession, into cloudData: inout CloudTimerData) {
        if let index = cloudData.sessions.firstIndex(where: { $0.id == session.id }) {
            cloudData.sessions[index] = session
        } else {
            cloudData.sessions.append(session)
        }

        if session.status == "Active" {
            cloudData.activeSession = session
        } else if cloudData.activeSession?.id == session.id {
            cloudData.activeSession = nil
        }
    }

    private func findLocalSession(id: String) -> TrackedSession? {
        if let activeSession, activeSession.id == id {
            return activeSession
        }
        return sessions.first(where: { $0.id == id })
    }

    private func makeTrackedSession(from cloud: CloudSession) throws -> TrackedSession {
        guard let startDate = parseISO8601(cloud.startTime) else {
            throw GoogleAppsScriptClientError.invalidResponse
        }

        let endDate = cloud.endTime.flatMap(parseISO8601)
        let segments = try cloud.segments.map { segment -> TrackedSegment in
            guard let start = parseISO8601(segment.startTime) else {
                throw GoogleAppsScriptClientError.invalidResponse
            }
            if let endString = segment.endTime, !endString.isEmpty {
                guard let end = parseISO8601(endString) else {
                    throw GoogleAppsScriptClientError.invalidResponse
                }
                return TrackedSegment(startedAt: start, endedAt: end)
            }
            return TrackedSegment(startedAt: start)
        }
        let isPaused = cloud.status == "Paused"
        let closedDuration = segments.reduce(0.0) { total, segment in
            guard let end = segment.endedAt else { return total }
            return total + max(0, end.timeIntervalSince(segment.startedAt))
        }
        let openSegment = segments.last(where: { $0.endedAt == nil })
        let pausedAt = isPaused ? (segments.last?.endedAt ?? Date()) : nil
        let elapsedBeforePause = openSegment == nil
            ? (cloud.durationMinutes.map { $0 * 60 } ?? closedDuration)
            : closedDuration
        return TrackedSession(
            id: cloud.id,
            taskID: cloud.taskId ?? cloud.id,
            activity: cloud.activity,
            details: cloud.details,
            category: cloud.category,
            startedAt: startDate,
            timerMode: SessionTimerMode(rawValue: cloud.timerMode ?? "") ?? .stopwatch,
            estimatedDurationMinutes: cloud.estimatedDurationMinutes,
            estimatedDurationSeconds: cloud.estimatedDurationSeconds,
            initialEstimatedDurationSeconds: cloud.initialEstimatedDurationSeconds,
            sessionEstimateChangeCount: cloud.sessionEstimateChangeCount ?? 0,
            taskEstimateChangeCount: cloud.taskEstimateChangeCount ?? 0,
            endedAt: endDate,
            elapsedBeforePause: elapsedBeforePause,
            lastResumedAt: openSegment?.startedAt ?? endDate,
            pausedAt: pausedAt,
            segments: segments,
            interruptionOverrideSeconds: cloud.interruptionOverrideSeconds,
            actualWorkOverrideSeconds: cloud.interruptionOverrideSeconds == nil
                ? nil
                : cloud.durationMinutes.map { $0 * 60 },
            interruptionParentSessionID: cloud.interruptionParentSessionID
        )
    }

    private func makeTrackedSession(from cloud: DeletedCloudSession) throws -> TrackedSession {
        guard let startDate = parseISO8601(cloud.startTime) else {
            throw GoogleAppsScriptClientError.invalidSessionData(
                "sessions[\(cloud.id)].startTime is not a valid ISO-8601 timestamp."
            )
        }
        let endDate = cloud.endTime.flatMap(parseISO8601)
        let segments = try cloud.segments.enumerated().map { index, segment -> TrackedSegment in
            guard let start = parseISO8601(segment.startTime) else {
                throw GoogleAppsScriptClientError.invalidSessionData(
                    "sessions[\(cloud.id)].segments[\(index)].startTime is not a valid ISO-8601 timestamp."
                )
            }
            if let endString = segment.endTime, !endString.isEmpty {
                guard let end = parseISO8601(endString) else {
                    throw GoogleAppsScriptClientError.invalidSessionData(
                        "sessions[\(cloud.id)].segments[\(index)].endTime is not a valid ISO-8601 timestamp."
                    )
                }
                return TrackedSegment(startedAt: start, endedAt: end)
            }
            return TrackedSegment(startedAt: start)
        }
        let closedDuration = segments.reduce(0.0) { total, segment in
            guard let end = segment.endedAt else { return total }
            return total + max(0, end.timeIntervalSince(segment.startedAt))
        }
        let elapsedBeforePause = cloud.durationMinutes.map { $0 * 60 } ?? closedDuration
        return TrackedSession(
            id: cloud.id,
            taskID: cloud.taskId ?? cloud.id,
            activity: cloud.activity,
            details: cloud.details,
            category: cloud.category,
            startedAt: startDate,
            timerMode: SessionTimerMode(rawValue: cloud.timerMode ?? "") ?? .stopwatch,
            estimatedDurationMinutes: cloud.estimatedDurationMinutes,
            estimatedDurationSeconds: cloud.estimatedDurationSeconds,
            sessionEstimateChangeCount: cloud.sessionEstimateChangeCount ?? 0,
            taskEstimateChangeCount: cloud.taskEstimateChangeCount ?? 0,
            endedAt: endDate,
            elapsedBeforePause: elapsedBeforePause,
            lastResumedAt: endDate,
            segments: segments,
            interruptionOverrideSeconds: cloud.interruptionOverrideSeconds,
            actualWorkOverrideSeconds: cloud.interruptionOverrideSeconds == nil
                ? nil
                : cloud.durationMinutes.map { $0 * 60 },
            interruptionParentSessionID: cloud.interruptionParentSessionID
        )
    }

    private func enqueue(
        _ type: TimerSyncActionType,
        sessionID: String,
        at date: Date,
        sessionSnapshot: TrackedSession? = nil
    ) {
        do {
            try TimerPersistence.enqueue(TimerSyncAction(
                id: UUID().uuidString,
                type: type,
                sessionID: sessionID,
                timestamp: date,
                sessionSnapshot: sessionSnapshot
            ))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func enqueueEstimateUpdate(
        sessionID: String,
        estimatedDurationSeconds: Int
    ) -> Bool {
        do {
            try TimerPersistence.enqueue(TimerSyncAction(
                id: UUID().uuidString,
                type: .updateEstimate,
                sessionID: sessionID,
                timestamp: Date(),
                estimatedDurationSeconds: estimatedDurationSeconds
            ))
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func enqueueInterruptionUpdate(
        sessionID: String,
        interruptionSeconds: Int
    ) -> Bool {
        do {
            try TimerPersistence.enqueue(TimerSyncAction(
                id: UUID().uuidString,
                type: .updateInterruption,
                sessionID: sessionID,
                timestamp: Date(),
                interruptionSeconds: interruptionSeconds
            ))
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func saveState() {
        do {
            try TimerPersistence.save(sessions: sessions, activeSession: activeSession)
        } catch {
            errorMessage = "Timer data could not be saved: \(error.localizedDescription)"
        }
    }

    private func startLiveActivity(for session: TrackedSession) {
        guard isAppForeground else { return }

        guard let sessionUUID = UUID(uuidString: session.id) else {
            errorMessage = "The timer started, but its Live Activity could not start because the session ID is invalid."
            return
        }

        guard let plugInsURL = Bundle.main.builtInPlugInsURL,
              FileManager.default.fileExists(
                atPath: plugInsURL.appendingPathComponent("TimeTrackerLiveActivity.appex").path
              ) else {
            errorMessage = "The timer started, but the installed app is missing its Live Activity extension. Reinstall with a signing method that keeps app extensions."
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = "The timer started, but Live Activities are disabled for Axiom. Enable them in iPhone Settings to show the timer on the Lock Screen and Dynamic Island."
            return
        }
        guard activeLiveActivity == nil else {
            liveActivity = activeLiveActivity
            synchronizeLiveActivityStopwatchRefresh()
            return
        }

        let activityAttributes = TimerActivityAttributes(
            activity: session.activity,
            category: session.category,
            startedAt: session.startedAt,
            sessionID: sessionUUID,
            taskID: session.taskIdentifier
        )
        let now = Date()
        let timerDurationSeconds = session.timerMode == .timer
            ? session.estimatedDurationSeconds.map { TimeInterval($0) }
            : nil
        let countdownEndDate = timerDurationSeconds.map {
            now.addingTimeInterval($0 - session.elapsed(at: now))
        }
        let contentState = TimerActivityAttributes.ContentState(
            isPaused: session.isPaused,
            elapsedBeforePause: session.elapsedBeforePause,
            taskElapsedBeforePause: previousTaskWork(for: session, at: now) + session.elapsedBeforePause,
            segmentStartedAt: session.isPaused
                ? nil
                : (session.segments.last?.startedAt ?? session.lastResumedAt ?? session.startedAt),
            timerDurationSeconds: timerDurationSeconds,
            countdownEndDate: countdownEndDate,
            isOvertime: timerDurationSeconds.map {
                TimerCountdownTimeline.isEstimateReached(
                    elapsed: session.elapsed(at: now),
                    duration: $0
                )
            } ?? false,
            alarmStyle: TimerAlarmNotifications.selectedStyle
        )
        do {
            liveActivity = try Activity.request(
                attributes: activityAttributes,
                content: ActivityContent(
                    state: contentState,
                    staleDate: TimerCountdownTimeline.activityStaleDate(
                        isPaused: contentState.isPaused,
                        countdownEndDate: contentState.countdownEndDate
                    )
                ),
                pushType: nil
            )
            synchronizeLiveActivityStopwatchRefresh()
        } catch {
            guard isAppForeground else { return }
            errorMessage = "The session synced, but its Live Activity could not start: \(error.localizedDescription)"
        }
    }

    private func refreshTimerLiveActivityOnForeground() {
        guard let session = activeSession,
              session.timerMode == .timer,
              let timerDurationSeconds = session.estimatedDurationSeconds.map({
                  TimeInterval($0)
              }),
              let activity = activeLiveActivity,
              sessionIDsMatch(activity.attributes.sessionID, session.id) else {
            return
        }

        let now = Date()
        let segmentStartedAt = session.segments.last(where: { $0.endedAt == nil })?.startedAt
            ?? session.lastResumedAt
            ?? session.startedAt
        let elapsed = session.elapsed(at: now)
        let countdownEndDate = session.isPaused
            ? nil
            : now.addingTimeInterval(timerDurationSeconds - elapsed)
        let state = TimerActivityAttributes.ContentState(
            isPaused: session.isPaused,
            elapsedBeforePause: session.elapsedBeforePause,
            taskElapsedBeforePause:
                previousTaskWork(for: session, at: now) + session.elapsedBeforePause,
            segmentStartedAt: session.isPaused ? session.pausedAt : segmentStartedAt,
            timerDurationSeconds: timerDurationSeconds,
            countdownEndDate: countdownEndDate,
            isOvertime: TimerCountdownTimeline.isEstimateReached(
                elapsed: elapsed,
                duration: timerDurationSeconds
            ),
            alarmStyle: activity.content.state.alarmStyle
        )

        Task {
            await activity.update(
                ActivityContent(
                    state: state,
                    staleDate: TimerCountdownTimeline.activityStaleDate(
                        isPaused: state.isPaused,
                        countdownEndDate: state.countdownEndDate
                    )
                )
            )
        }
    }

    private func previousTaskWork(for session: TrackedSession, at date: Date) -> TimeInterval {
        var seenSessionIDs = Set<String>()
        return sessions
            .filter {
                $0.id != session.id &&
                    $0.taskIdentifier == session.taskIdentifier &&
                    !pendingSessionDeletionIDs.contains($0.id) &&
                    seenSessionIDs.insert($0.id).inserted
            }
            .reduce(0.0) { $0 + $1.elapsed(at: $1.endedAt ?? date) }
    }

    private func synchronizeLiveActivityStopwatchRefresh() {
        guard isAppForeground,
              let session = activeSession,
              session.timerMode == .stopwatch,
              let activity = activeLiveActivity,
              sessionIDsMatch(activity.attributes.sessionID, session.id) else {
            liveActivityStopwatchRefreshGeneration = UUID()
            liveActivityStopwatchRefreshTask?.cancel()
            liveActivityStopwatchRefreshTask = nil
            return
        }

        guard liveActivityStopwatchRefreshTask == nil else { return }
        let generation = UUID()
        liveActivityStopwatchRefreshGeneration = generation
        liveActivityStopwatchRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                } catch {
                    break
                }

                guard let self,
                      self.liveActivityStopwatchRefreshGeneration == generation,
                      self.isAppForeground,
                      let currentActivity = self.activeLiveActivity,
                      self.sessionIDsMatch(currentActivity.attributes.sessionID, session.id) else {
                    break
                }

                let currentSession: TrackedSession
                do {
                    guard let persistedSession = try TimerPersistence.loadActiveSession(),
                          persistedSession.id == session.id else {
                        self.refreshFromPersistence()
                        break
                    }
                    currentSession = persistedSession
                } catch {
                    self.errorMessage =
                        "The running timer could not be refreshed for the Live Activity: " +
                            error.localizedDescription
                    break
                }

                if currentSession.isPaused {
                    let taskElapsedBeforePause =
                        self.previousTaskWork(for: currentSession, at: Date()) +
                        currentSession.elapsedBeforePause
                    let isOvertime = currentActivity.content.state.timerDurationSeconds.map {
                        TimerCountdownTimeline.isEstimateReached(
                            elapsed: currentSession.elapsedBeforePause,
                            duration: $0
                        )
                    } ?? false
                    if !currentActivity.content.state.isPaused ||
                        currentActivity.content.state.elapsedBeforePause != currentSession.elapsedBeforePause ||
                        currentActivity.content.state.taskElapsedBeforePause != taskElapsedBeforePause ||
                        currentActivity.content.state.isOvertime != isOvertime {
                        let pausedState = TimerActivityAttributes.ContentState(
                            isPaused: true,
                            elapsedBeforePause: currentSession.elapsedBeforePause,
                            taskElapsedBeforePause: taskElapsedBeforePause,
                            segmentStartedAt: currentSession.pausedAt,
                            timerDurationSeconds: currentActivity.content.state.timerDurationSeconds,
                            isOvertime: isOvertime,
                            alarmStyle: currentActivity.content.state.alarmStyle
                        )
                        await currentActivity.update(
                            ActivityContent(state: pausedState, staleDate: nil)
                        )
                    }
                    if self.activeSession?.isPaused != true {
                        self.activeSession = currentSession
                    }
                    continue
                }
                guard currentSession.timerMode == .stopwatch else { break }

                let segmentStartedAt = currentSession.segments.last?.startedAt
                    ?? currentSession.lastResumedAt
                    ?? currentSession.startedAt
                let activityState = currentActivity.content.state
                let taskElapsedBeforePause =
                    self.previousTaskWork(for: currentSession, at: Date()) +
                    currentSession.elapsedBeforePause
                if activityState.isPaused ||
                   activityState.elapsedBeforePause != currentSession.elapsedBeforePause ||
                   activityState.taskElapsedBeforePause != taskElapsedBeforePause ||
                   activityState.segmentStartedAt != segmentStartedAt {
                    let refreshedState = TimerActivityAttributes.ContentState(
                        isPaused: false,
                        elapsedBeforePause: currentSession.elapsedBeforePause,
                        taskElapsedBeforePause: taskElapsedBeforePause,
                        segmentStartedAt: segmentStartedAt,
                        alarmStyle: activityState.alarmStyle
                    )
                    await currentActivity.update(
                        ActivityContent(state: refreshedState, staleDate: nil)
                    )
                }
                if self.activeSession?.isPaused == true {
                    self.activeSession = currentSession
                }
            }

            guard let self,
                  self.liveActivityStopwatchRefreshGeneration == generation else {
                return
            }
            self.liveActivityStopwatchRefreshTask = nil
        }
    }

    private func startEstimateAlertMonitor(for session: TrackedSession) {
        estimateAlertMonitorTask?.cancel()
        estimateAlertMonitorTask = nil
        guard isAppForeground,
              !session.isPaused,
              let estimate = session.estimatedDurationSeconds,
              let estimateDeadline = estimateDeadline(for: session) else {
            return
        }

        let alertAt = estimateDeadline.addingTimeInterval(0.1)
        estimateAlertMonitorTask = Task { [weak self] in
            let delay = alertAt.timeIntervalSinceNow
            if delay > 0 {
                do {
                    try await Task.sleep(
                        nanoseconds: UInt64(delay * 1_000_000_000)
                    )
                } catch {
                    return
                }
            }
            guard let self,
                  !Task.isCancelled,
                  let currentSession = self.activeSession,
                  currentSession.id == session.id,
                  !currentSession.isPaused,
                  currentSession.elapsed(at: Date()) >=
                    TimeInterval(estimate) + 0.1 else {
                return
            }
            TimerAlarmService.shared.triggerCompletionAlert(
                sessionID: currentSession.id,
                style: TimerAlarmNotifications.selectedStyle
            )
        }
    }

    private func estimateDeadline(for session: TrackedSession) -> Date? {
        guard let estimate = session.estimatedDurationSeconds else { return nil }
        let segmentStartedAt = session.segments.last(where: {
            $0.endedAt == nil
        })?.startedAt ?? session.lastResumedAt ?? session.startedAt
        let remaining = TimeInterval(estimate) - session.elapsedBeforePause
        return segmentStartedAt.addingTimeInterval(max(0, remaining))
    }

    private func ensureEstimateNotification(for session: TrackedSession) {
        guard !session.isPaused, session.estimatedDurationSeconds != nil else { return }
        let sessionID = session.id
        Task { [weak self] in
            do {
                let hasScheduledAlarm = try await TimerAlarmNotifications.hasScheduledAlarm(
                    sessionID: sessionID
                )
                guard !hasScheduledAlarm else { return }
            } catch {
                guard let self, self.activeSession?.id == sessionID else { return }
                self.errorMessage =
                    "The scheduled iPhone alarm could not be checked: \(error.localizedDescription)"
                return
            }
            guard let self,
                  let activeSession = self.activeSession,
                  activeSession.id == sessionID,
                  !activeSession.isPaused else {
                return
            }
            self.scheduleEstimateNotification(for: activeSession)
        }
    }

    private func scheduleEstimateNotification(for session: TrackedSession) {
        guard !session.isPaused, session.estimatedDurationSeconds != nil else { return }
        let generation = UUID()
        alarmNotificationGeneration = generation

        Task { [weak self] in
            let result = await TimerAlarmNotifications.schedule(for: session)
            guard let self,
                  self.alarmNotificationGeneration == generation,
                  let activeSession = self.activeSession,
                  activeSession.id == session.id,
                  !activeSession.isPaused else {
                return
            }
            if let message = result.noticeMessage {
                self.errorMessage = message
            }
        }
    }

    private func endLiveActivity(for session: TrackedSession) async {
        guard let activity = activeLiveActivity,
              sessionIDsMatch(activity.attributes.sessionID, session.id) else {
            return
        }
        let finalState = TimerActivityAttributes.ContentState(
            isPaused: true,
            elapsedBeforePause: session.duration,
            taskElapsedBeforePause: taskElapsed(for: session, at: session.endedAt ?? Date()),
            segmentStartedAt: session.endedAt
        )
        await activity.end(
            ActivityContent(state: finalState, staleDate: nil),
            dismissalPolicy: .immediate
        )
        liveActivity = nil
    }

    private func endAnyLiveActivity() async {
        guard let activity = activeLiveActivity else {
            liveActivity = nil
            return
        }
        let state = activity.content.state
        await activity.end(
            ActivityContent(state: state, staleDate: nil),
            dismissalPolicy: .immediate
        )
        liveActivity = nil
    }

    private var activeLiveActivity: Activity<TimerActivityAttributes>? {
        Activity<TimerActivityAttributes>.activities.first {
            $0.activityState == .active || $0.activityState == .stale
        }
    }

    private func presentingViewController() -> UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
    }

    private func sessionIDsMatch(_ activityID: UUID?, _ sessionID: String) -> Bool {
        guard let activityID, let sessionUUID = UUID(uuidString: sessionID) else {
            return false
        }
        return activityID == sessionUUID
    }

    private func iso8601(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private func parseISO8601(_ value: String) -> Date? {
        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractionalFormatter.date(from: value) ??
            ISO8601DateFormatter().date(from: value)
    }
}
