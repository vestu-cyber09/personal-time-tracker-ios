import Foundation

struct CloudSession: Decodable {
    let id: String
    let taskId: String?
    let activity: String
    let category: String
    let startTime: String
    let endTime: String?
    let durationMinutes: Double?
    let estimatedDurationMinutes: Int?
    let estimatedDurationSeconds: Int?
    let sessionEstimateChangeCount: Int?
    let taskEstimateChangeCount: Int?
    let timerMode: String?
    let interruptionMinutes: Double?
    let status: String
    let segments: [CloudSessionSegment]
}

struct DeletedCloudSession: Decodable, Identifiable {
    let id: String
    let taskId: String?
    let activity: String
    let category: String
    let startTime: String
    let endTime: String?
    let durationMinutes: Double?
    let estimatedDurationMinutes: Int?
    let estimatedDurationSeconds: Int?
    let sessionEstimateChangeCount: Int?
    let taskEstimateChangeCount: Int?
    let timerMode: String?
    let segments: [CloudSessionSegment]
    let backedUpAt: String?

    private enum CodingKeys: String, CodingKey {
        case id
        case taskId
        case activity
        case category
        case startTime
        case endTime
        case durationMinutes
        case estimatedDurationMinutes
        case estimatedDurationSeconds
        case sessionEstimateChangeCount
        case taskEstimateChangeCount
        case timerMode
        case segments
        case backedUpAt
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        taskId = try values.decodeIfPresent(String.self, forKey: .taskId)
        activity = try values.decode(String.self, forKey: .activity)
        category = try values.decode(String.self, forKey: .category)
        startTime = try values.decode(String.self, forKey: .startTime)
        endTime = try values.decodeIfPresent(String.self, forKey: .endTime)
        durationMinutes = try values.decodeIfPresent(Double.self, forKey: .durationMinutes)
        estimatedDurationMinutes = try values.decodeIfPresent(Int.self, forKey: .estimatedDurationMinutes)
        estimatedDurationSeconds = try values.decodeIfPresent(Int.self, forKey: .estimatedDurationSeconds)
        sessionEstimateChangeCount = try values.decodeIfPresent(Int.self, forKey: .sessionEstimateChangeCount)
        taskEstimateChangeCount = try values.decodeIfPresent(Int.self, forKey: .taskEstimateChangeCount)
        timerMode = try values.decodeIfPresent(String.self, forKey: .timerMode)
        segments = try values.decodeIfPresent([CloudSessionSegment].self, forKey: .segments) ?? []
        backedUpAt = try values.decodeIfPresent(String.self, forKey: .backedUpAt)
    }
}

struct DeletedSessionsData: Decodable {
    let sessions: [DeletedCloudSession]
}

struct DeletedSessionsMutationResult: Decodable {
    let changedCount: Int
}

struct CloudSessionSegment: Decodable {
    let startTime: String
    let endTime: String?
}

struct CloudTimerData: Decodable {
    let sessions: [CloudSession]
    let activeSession: CloudSession?
    let categories: [String]
    let sleepRecords: [CloudSleepRecord]
    let productiveCategories: [String]
    let unproductiveCategories: [String]
    let personalCategories: [String]
    let serverTime: String

    private enum CodingKeys: String, CodingKey {
        case sessions
        case activeSession
        case categories
        case sleepRecords
        case productiveCategories
        case unproductiveCategories
        case personalCategories
        case serverTime
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        sessions = try values.decode([CloudSession].self, forKey: .sessions)
        activeSession = try values.decodeIfPresent(CloudSession.self, forKey: .activeSession)
        categories = try values.decodeIfPresent([String].self, forKey: .categories) ?? []
        sleepRecords = try values.decodeIfPresent([CloudSleepRecord].self, forKey: .sleepRecords) ?? []
        productiveCategories = try values.decodeIfPresent([String].self, forKey: .productiveCategories) ?? []
        unproductiveCategories = try values.decodeIfPresent([String].self, forKey: .unproductiveCategories) ?? []
        personalCategories = try values.decodeIfPresent([String].self, forKey: .personalCategories) ?? []
        serverTime = try values.decode(String.self, forKey: .serverTime)
    }
}

struct CloudSleepRecord: Decodable, Identifiable, Equatable {
    let wakeUpDate: String
    let sleepStartTime: String
    let wakeUpTime: String
    let durationMinutes: Double
    let quality: String?
    let updated: Bool?
    let sessionId: String?

    var id: String { sessionId ?? "\(wakeUpDate)-\(sleepStartTime)-\(wakeUpTime)" }
}

struct DeletedSessionsResult: Decodable {
    let deletedCount: Int
    let alreadyAbsentCount: Int?
}

struct DeletedSessionIntervalResult: Decodable {
    let deleted: Bool
    let session: CloudSession?
}

private struct APIEnvelope<Value: Decodable>: Decodable {
    let ok: Bool
    let result: Value?
    let error: String?
}

enum GoogleAppsScriptClientError: LocalizedError {
    case endpointNotConfigured
    case invalidResponse
    case rejected(String)
    case missingResult

    var errorDescription: String? {
        switch self {
        case .endpointNotConfigured:
            return "The shared tracker URL has not been configured in the iPhone app."
        case .invalidResponse:
            return "The shared tracker returned an unreadable response."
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
        idToken: String
    ) async throws -> Value {
        guard let url = URL(string: endpointURLString),
              url.scheme == "https",
              !endpointURLString.contains("SET_APPS_SCRIPT_WEB_APP_URL") else {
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

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw GoogleAppsScriptClientError.invalidResponse
        }

        let envelope: APIEnvelope<Value>
        do {
            envelope = try JSONDecoder().decode(APIEnvelope<Value>.self, from: data)
        } catch {
            throw GoogleAppsScriptClientError.invalidResponse
        }
        guard envelope.ok else {
            throw GoogleAppsScriptClientError.rejected(
                envelope.error ?? "The shared tracker rejected the request."
            )
        }
        guard let result = envelope.result else {
            throw GoogleAppsScriptClientError.missingResult
        }
        return result
    }
}
