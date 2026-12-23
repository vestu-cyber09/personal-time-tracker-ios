import Foundation

struct CloudSession: Decodable {
    let id: String
    let taskId: String?
    let activity: String
    let details: String?
    let category: String
    let startTime: String
    let endTime: String?
    let durationMinutes: Double?
    let estimatedDurationMinutes: Int?
    let estimatedDurationSeconds: Int?
    let initialEstimatedDurationSeconds: Int?
    let sessionEstimateChangeCount: Int?
    let taskEstimateChangeCount: Int?
    let interruptionOverrideSeconds: Int?
    let timerMode: String?
    let interruptionMinutes: Double?
    let status: String
    let segments: [CloudSessionSegment]
}

struct DeletedCloudSession: Codable, Identifiable {
    let id: String
    let taskId: String?
    let activity: String
    let details: String?
    let category: String
    let startTime: String
    let endTime: String?
    let durationMinutes: Double?
    let estimatedDurationMinutes: Int?
    let estimatedDurationSeconds: Int?
    let sessionEstimateChangeCount: Int?
    let taskEstimateChangeCount: Int?
    let interruptionOverrideSeconds: Int?
    let timerMode: String?
    let segments: [CloudSessionSegment]
    let backedUpAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId
        case activity
        case details
        case category
        case startTime
        case endTime
        case durationMinutes
        case estimatedDurationMinutes
        case estimatedDurationSeconds
        case sessionEstimateChangeCount
        case taskEstimateChangeCount
        case interruptionOverrideSeconds
        case timerMode
        case segments
        case backedUpAt
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        taskId = try values.decodeIfPresent(String.self, forKey: .taskId)
        activity = try values.decode(String.self, forKey: .activity)
        details = try values.decodeIfPresent(String.self, forKey: .details)
        category = try values.decode(String.self, forKey: .category)
        startTime = try values.decode(String.self, forKey: .startTime)
        endTime = try values.decodeIfPresent(String.self, forKey: .endTime)
        durationMinutes = try values.decodeOptionalNumber(forKey: .durationMinutes)
        estimatedDurationMinutes = try values.decodeOptionalInteger(forKey: .estimatedDurationMinutes)
        estimatedDurationSeconds = try values.decodeOptionalInteger(forKey: .estimatedDurationSeconds)
        sessionEstimateChangeCount = try values.decodeOptionalInteger(
            forKey: .sessionEstimateChangeCount
        )
        taskEstimateChangeCount = try values.decodeOptionalInteger(
            forKey: .taskEstimateChangeCount
        )
        interruptionOverrideSeconds = try values.decodeOptionalInteger(
            forKey: .interruptionOverrideSeconds
        )
        timerMode = try values.decodeIfPresent(String.self, forKey: .timerMode)
        segments = try values.decodeIfPresent([CloudSessionSegment].self, forKey: .segments) ?? []
        backedUpAt = try values.decodeIfPresent(String.self, forKey: .backedUpAt)
    }
}

private extension KeyedDecodingContainer where Key == DeletedCloudSession.CodingKeys {
    func decodeOptionalNumber(forKey key: Key) throws -> Double? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return nil }
        if let number = try? decode(Double.self, forKey: key) {
            return number
        }
        if let string = try? decode(String.self, forKey: key) {
            guard !string.isEmpty else { return nil }
            guard let number = Double(string) else {
                throw DecodingError.typeMismatch(
                    Double.self,
                    DecodingError.Context(
                        codingPath: codingPath + [key],
                        debugDescription: "Expected a numeric string."
                    )
                )
            }
            return number
        }
        throw DecodingError.typeMismatch(
            Double.self,
            DecodingError.Context(
                codingPath: codingPath + [key],
                debugDescription: "Expected a number or numeric string."
            )
        )
    }

    func decodeOptionalInteger(forKey key: Key) throws -> Int? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return nil }
        if let integer = try? decode(Int.self, forKey: key) {
            return integer
        }
        if let number = try? decode(Double.self, forKey: key),
           let integer = Int(exactly: number) {
            return integer
        }
        if let string = try? decode(String.self, forKey: key) {
            guard !string.isEmpty else { return nil }
            guard let integer = Int(string) else {
                throw DecodingError.typeMismatch(
                    Int.self,
                    DecodingError.Context(
                        codingPath: codingPath + [key],
                        debugDescription: "Expected an integer string."
                    )
                )
            }
            return integer
        }
        throw DecodingError.typeMismatch(
            Int.self,
            DecodingError.Context(
                codingPath: codingPath + [key],
                debugDescription: "Expected an integer or integer string."
            )
        )
    }
}

struct DeletedSessionsData: Decodable {
    let sessions: [DeletedCloudSession]
    let nextOffset: Int?
    let totalCount: Int?
}

struct SessionHistoryPageData: Decodable {
    let sessions: [CloudSession]
    let nextOffset: Int?
}

struct SleepHistoryPageData: Decodable {
    let sleepRecords: [CloudSleepRecord]
    let nextOffset: Int?
}

struct DeletedSessionsMutationResult: Decodable {
    let changedCount: Int
}

struct CloudSessionSegment: Codable {
    let startTime: String
    let endTime: String?
}

struct CloudTimerData: Decodable {
    var sessions: [CloudSession]
    var activeSession: CloudSession?
    let isFullSnapshot: Bool
    let deletedSessionIDs: [String]
    let categories: [String]
    let sleepRecords: [CloudSleepRecord]
    let productiveCategories: [String]
    let unproductiveCategories: [String]
    let personalCategories: [String]
    let serverTime: String
    let syncRevision: Int?
    let includesSleepRecords: Bool
    let nextSessionOffset: Int?
    let nextSleepOffset: Int?
    let recentlyDeletedSessions: [DeletedCloudSession]
    let recentlyDeletedNextOffset: Int?
    let recentlyDeletedTotalCount: Int?
    let sessionHistoryTotalCount: Int?

    private enum CodingKeys: String, CodingKey {
        case sessions
        case activeSession
        case isFullSnapshot
        case deletedSessionIDs
        case categories
        case sleepRecords
        case productiveCategories
        case unproductiveCategories
        case personalCategories
        case serverTime
        case syncRevision
        case includesSleepRecords
        case nextSessionOffset
        case nextSleepOffset
        case recentlyDeletedSessions
        case recentlyDeletedNextOffset
        case recentlyDeletedTotalCount
        case sessionHistoryTotalCount
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        sessions = try values.decode([CloudSession].self, forKey: .sessions)
        activeSession = try values.decodeIfPresent(CloudSession.self, forKey: .activeSession)
        isFullSnapshot = try values.decodeIfPresent(Bool.self, forKey: .isFullSnapshot) ?? true
        deletedSessionIDs = try values.decodeIfPresent([String].self, forKey: .deletedSessionIDs) ?? []
        categories = try values.decodeIfPresent([String].self, forKey: .categories) ?? []
        sleepRecords = try values.decodeIfPresent([CloudSleepRecord].self, forKey: .sleepRecords) ?? []
        productiveCategories = try values.decodeIfPresent([String].self, forKey: .productiveCategories) ?? []
        unproductiveCategories = try values.decodeIfPresent([String].self, forKey: .unproductiveCategories) ?? []
        personalCategories = try values.decodeIfPresent([String].self, forKey: .personalCategories) ?? []
        serverTime = try values.decode(String.self, forKey: .serverTime)
        syncRevision = try values.decodeIfPresent(Int.self, forKey: .syncRevision)
        includesSleepRecords = try values.decodeIfPresent(
            Bool.self,
            forKey: .includesSleepRecords
        ) ?? true
        nextSessionOffset = try values.decodeIfPresent(Int.self, forKey: .nextSessionOffset)
        nextSleepOffset = try values.decodeIfPresent(Int.self, forKey: .nextSleepOffset)
        recentlyDeletedSessions = try values.decodeIfPresent(
            [DeletedCloudSession].self,
            forKey: .recentlyDeletedSessions
        ) ?? []
        recentlyDeletedNextOffset = try values.decodeIfPresent(Int.self, forKey: .recentlyDeletedNextOffset)
        recentlyDeletedTotalCount = try values.decodeIfPresent(Int.self, forKey: .recentlyDeletedTotalCount)
        sessionHistoryTotalCount = try values.decodeIfPresent(
            Int.self,
            forKey: .sessionHistoryTotalCount
        )
    }
}

struct CloudSleepRecord: Codable, Identifiable, Equatable {
    let wakeUpDate: String
    let sleepStartTime: String
    let wakeUpTime: String
    let durationMinutes: Double
    let quality: String?
    let updated: Bool?
    let sessionId: String?

    var id: String { sessionId ?? "\(wakeUpDate)-\(sleepStartTime)-\(wakeUpTime)" }
}

enum TimerCloudCache {
    private static let sleepHistoryCacheKey = "timerSleepHistoryCache"
    private static let recentlyDeletedCacheKey = "timerRecentlyDeletedCache"

    static func loadSleepHistory() -> [CloudSleepRecord] {
        guard let data = UserDefaults.standard.data(forKey: sleepHistoryCacheKey) else { return [] }
        return (try? JSONDecoder().decode([CloudSleepRecord].self, from: data)) ?? []
    }

    static func saveSleepHistory(_ records: [CloudSleepRecord]) {
        guard let data = try? JSONEncoder().encode(records) else { return }
        UserDefaults.standard.set(data, forKey: sleepHistoryCacheKey)
    }

    static func loadRecentlyDeleted() -> [DeletedCloudSession] {
        guard let data = UserDefaults.standard.data(forKey: recentlyDeletedCacheKey) else { return [] }
        return (try? JSONDecoder().decode([DeletedCloudSession].self, from: data)) ?? []
    }

    static func saveRecentlyDeleted(_ sessions: [DeletedCloudSession]) {
        guard let data = try? JSONEncoder().encode(sessions) else { return }
        UserDefaults.standard.set(data, forKey: recentlyDeletedCacheKey)
    }
}

struct DeletedSessionsResult: Decodable {
    let deletedCount: Int
    let alreadyAbsentCount: Int?
}

struct DeletedSessionIntervalResult: Decodable {
    let deleted: Bool
    let session: CloudSession?
}

struct TrackerBackupResult: Decodable {
    let success: Bool
    let fileName: String
    let url: String
    let backedUpAt: String
    let error: String?
}

enum TrackerBackupSource: String {
    case manual = "Manual"
    case automatic = "Auto"
}

enum TrackerBackupPersistence {
    static let pendingKey = "trackerBackupPending"
    static let pendingMessageKey = "trackerBackupPendingMessage"
    static let latestFileNameKey = "trackerBackupLatestFileName"
    static let latestURLKey = "trackerBackupLatestURL"
    static let latestDateKey = "trackerBackupLatestDate"
    static let latestSourceKey = "trackerBackupLatestSource"

    private static let mutationActions: Set<String> = [
        "startSession",
        "updateSessionEstimate",
        "updateSessionInterruption",
        "stopSession",
        "deleteCompletedSessions",
        "restoreDeletedSessions",
        "permanentlyDeleteDeletedSessions",
        "deleteCompletedSessionInterval",
        "pauseSession",
        "resumeSession",
        "importCompletedSession",
        "saveSleepRecord"
    ]

    static var needsRetry: Bool {
        UserDefaults.standard.bool(forKey: pendingKey)
    }

    static func shouldQueueAfterFailure(action: String) -> Bool {
        mutationActions.contains(action) || action == "createTrackerBackup"
    }

    static func markPending(_ message: String) {
        UserDefaults.standard.set(true, forKey: pendingKey)
        UserDefaults.standard.set(message, forKey: pendingMessageKey)
    }

    static func record(_ result: TrackerBackupResult, source: TrackerBackupSource) {
        guard result.success else {
            markPending(result.error ?? "Google Drive did not confirm the backup.")
            return
        }
        UserDefaults.standard.set(false, forKey: pendingKey)
        UserDefaults.standard.removeObject(forKey: pendingMessageKey)
        UserDefaults.standard.set(result.fileName, forKey: latestFileNameKey)
        UserDefaults.standard.set(result.url, forKey: latestURLKey)
        UserDefaults.standard.set(result.backedUpAt, forKey: latestDateKey)
        UserDefaults.standard.set(source.rawValue, forKey: latestSourceKey)
    }
}

private struct APIEnvelope<Value: Decodable>: Decodable {
    let ok: Bool
    let result: Value?
    let error: String?
    let backup: TrackerBackupResult?
}

enum GoogleAppsScriptClientError: LocalizedError {
    case endpointNotConfigured
    case invalidResponse
    case unreadableResponse(String)
    case invalidSessionData(String)
    case rejected(String)
    case missingResult

    var errorDescription: String? {
        switch self {
        case .endpointNotConfigured:
            return "The shared tracker URL has not been configured in the iPhone app."
        case .invalidResponse:
            return "The shared tracker returned an unreadable response."
        case .unreadableResponse(let detail):
            return "The shared tracker returned an unreadable response: \(detail)"
        case .invalidSessionData(let detail):
            return "The shared tracker returned invalid deleted-session data: \(detail)"
        case .rejected(let message):
            return message
        case .missingResult:
            return "The shared tracker returned no session data."
        }
    }
}

struct GoogleAppsScriptClient {
    let endpointURLString: String

    func request<Value: Decodable>(
        action: String,
        parameters: [Any] = [],
        idToken: String,
        backupSource: TrackerBackupSource? = nil
    ) async throws -> Value {
        guard let url = URL(string: endpointURLString),
              url.scheme == "https",
              !endpointURLString.contains("SET_APPS_SCRIPT_WEB_APP_URL") else {
            if TrackerBackupPersistence.shouldQueueAfterFailure(action: action) {
                TrackerBackupPersistence.markPending(
                    "A Drive backup is queued until the tracker URL is configured."
                )
            }
            throw GoogleAppsScriptClientError.endpointNotConfigured
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "action": action,
            "parameters": parameters,
            "idToken": idToken
        ])

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            if TrackerBackupPersistence.shouldQueueAfterFailure(action: action) {
                TrackerBackupPersistence.markPending(
                    "A Drive backup is queued until the connection is restored."
                )
            }
            throw error
        }
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            let status = (response as? HTTPURLResponse).map {
                "HTTP \($0.statusCode)"
            } ?? "no HTTP response"
            if TrackerBackupPersistence.shouldQueueAfterFailure(action: action) {
                TrackerBackupPersistence.markPending(
                    "A Drive backup is queued after \(status)."
                )
            }
            throw GoogleAppsScriptClientError.unreadableResponse(
                "\(action) returned \(status)."
            )
        }

        let envelope: APIEnvelope<Value>
        do {
            envelope = try JSONDecoder().decode(APIEnvelope<Value>.self, from: data)
        } catch {
            if TrackerBackupPersistence.shouldQueueAfterFailure(action: action) {
                TrackerBackupPersistence.markPending(
                    "The server response could not confirm the Drive backup."
                )
            }
            throw GoogleAppsScriptClientError.unreadableResponse(
                "\(action) JSON decoding failed at \(decodingPath(for: error))."
            )
        }
        guard envelope.ok else {
            if TrackerBackupPersistence.shouldQueueAfterFailure(action: action) {
                TrackerBackupPersistence.markPending(
                    envelope.error ?? "A Drive backup is queued after the request failed."
                )
            }
            throw GoogleAppsScriptClientError.rejected(
                envelope.error ?? "The shared tracker rejected the request."
            )
        }
        if let backup = envelope.backup {
            let source = backupSource ?? (
                action == "createTrackerBackup" ? .manual : .automatic
            )
            TrackerBackupPersistence.record(backup, source: source)
        } else if TrackerBackupPersistence.shouldQueueAfterFailure(action: action) {
            TrackerBackupPersistence.markPending(
                "The server did not confirm a Google Drive backup."
            )
        }
        guard let result = envelope.result else {
            throw GoogleAppsScriptClientError.missingResult
        }
        return result
    }

    private func decodingPath(for error: Error) -> String {
        let context: DecodingError.Context
        switch error {
        case let DecodingError.typeMismatch(_, decodingContext),
             let DecodingError.valueNotFound(_, decodingContext),
             let DecodingError.keyNotFound(_, decodingContext),
             let DecodingError.dataCorrupted(decodingContext):
            context = decodingContext
        default:
            return String(describing: error)
        }
        let path = context.codingPath.map(\.stringValue).joined(separator: ".")
        let location = path.isEmpty ? "response" : path
        return "\(location): \(context.debugDescription)"
    }
}
