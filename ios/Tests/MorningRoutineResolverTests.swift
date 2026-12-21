import Foundation

func testDate(_ value: String) -> Date {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    guard let date = formatter.date(from: value) else {
        fatalError("Invalid test date: \(value)")
    }
    return date
}

func testSession(
    id: String,
    category: String,
    start: Date,
    end: Date?,
    segments: [TrackedSegment] = []
) -> TrackedSession {
    TrackedSession(
        id: id,
        activity: id,
        category: category,
        startedAt: start,
        endedAt: end,
        segments: segments
    )
}

do {
    let taskSession = TrackedSession(
        id: "session-current",
        taskID: "task-shared",
        activity: "Draft",
        category: "Business",
        startedAt: testDate("2026-12-16T08:00:00+05:30")
    )
    let encoded = try JSONEncoder().encode(taskSession)
    let decoded = try JSONDecoder().decode(TrackedSession.self, from: encoded)
    precondition(decoded.taskIdentifier == "task-shared")

    guard var legacyObject = try JSONSerialization.jsonObject(with: encoded) as? [String: Any] else {
        fatalError("The encoded task session was not a JSON object.")
    }
    legacyObject.removeValue(forKey: "taskID")
    let legacyData = try JSONSerialization.data(withJSONObject: legacyObject)
    let legacyDecoded = try JSONDecoder().decode(TrackedSession.self, from: legacyData)
    precondition(legacyDecoded.taskIdentifier == "session-current")
} catch {
    fatalError("Task session identity did not round-trip: \(error)")
}

let wake = testDate("2026-12-11T08:00:00+05:30")
let now = testDate("2026-12-12T12:00:00+05:30")

let shortWait = testSession(
    id: "short-wait",
    category: "Business",
    start: wake.addingTimeInterval(15 * 60),
    end: wake.addingTimeInterval(45 * 60)
)
let shortWaitResult = MorningRoutineResolver.resolve(after: wake, sessions: [shortWait], now: now)
precondition(shortWaitResult.firstActivityAt == shortWait.startedAt)
precondition(shortWaitResult.duration == 15 * 60)

let entertainment = testSession(
    id: "entertainment",
    category: "Entertainment",
    start: wake.addingTimeInterval(5 * 60),
    end: wake.addingTimeInterval(10 * 60)
)
let laterBusiness = testSession(
    id: "later-business",
    category: "Business",
    start: wake.addingTimeInterval(20 * 60),
    end: wake.addingTimeInterval(50 * 60)
)
let laterPersonal = testSession(
    id: "later-personal",
    category: "Personal",
    start: wake.addingTimeInterval(30 * 60),
    end: wake.addingTimeInterval(40 * 60)
)
let entertainmentResult = MorningRoutineResolver.resolve(
    after: wake,
    sessions: [laterPersonal, entertainment, laterBusiness],
    now: now
)
precondition(entertainmentResult.firstActivityAt == laterBusiness.startedAt)
precondition(entertainmentResult.duration == 20 * 60)

let noActivity = MorningRoutineResolver.resolve(
    after: wake,
    sessions: [entertainment],
    now: now
)
precondition(noActivity.firstActivityAt == nil)
precondition(noActivity.duration == nil)

let previousActivity = testSession(
    id: "previous",
    category: "Business",
    start: wake.addingTimeInterval(-60 * 60),
    end: wake.addingTimeInterval(-30 * 60)
)
let nextDayActivity = testSession(
    id: "next-day",
    category: "Studies",
    start: testDate("2026-12-12T00:10:00+05:30"),
    end: testDate("2026-12-12T00:40:00+05:30")
)
let olderRecordResult = MorningRoutineResolver.resolve(
    after: wake,
    sessions: [previousActivity, nextDayActivity],
    now: now
)
precondition(olderRecordResult.firstActivityAt == nextDayActivity.startedAt)
precondition(olderRecordResult.duration == 16 * 60 * 60 + 10 * 60)

let activityStartedBeforeWake = testSession(
    id: "ongoing-at-wake",
    category: "Business",
    start: wake.addingTimeInterval(-15 * 60),
    end: wake.addingTimeInterval(10 * 60)
)
let ongoingActivityResult = MorningRoutineResolver.resolve(
    after: wake,
    sessions: [activityStartedBeforeWake],
    now: now
)
precondition(ongoingActivityResult.firstActivityAt == wake)

let resumedBusinessEnd = wake.addingTimeInterval(30 * 60)
let resumedBusiness = testSession(
    id: "resumed-business",
    category: "Business",
    start: wake.addingTimeInterval(-30 * 60),
    end: resumedBusinessEnd,
    segments: [
        TrackedSegment(
            startedAt: wake.addingTimeInterval(-30 * 60),
            endedAt: wake.addingTimeInterval(-20 * 60)
        ),
        TrackedSegment(
            startedAt: wake.addingTimeInterval(10 * 60),
            endedAt: resumedBusinessEnd
        )
    ]
)
let resumedBusinessResult = MorningRoutineResolver.resolve(
    after: wake,
    sessions: [resumedBusiness],
    now: now
)
precondition(resumedBusinessResult.firstActivityAt == wake.addingTimeInterval(10 * 60))

let interruptionStart = wake.addingTimeInterval(60 * 60)
let interruptionEnd = interruptionStart.addingTimeInterval(30 * 60)
let interruptedBusiness = testSession(
    id: "interrupted-business",
    category: "Business",
    start: interruptionStart,
    end: interruptionEnd,
    segments: [
        TrackedSegment(
            startedAt: interruptionStart,
            endedAt: interruptionStart.addingTimeInterval(10 * 60)
        ),
        TrackedSegment(
            startedAt: interruptionStart.addingTimeInterval(20 * 60),
            endedAt: interruptionEnd
        )
    ]
)
let recordedEntertainment = testSession(
    id: "recorded-entertainment",
    category: "Entertainment",
    start: interruptionStart.addingTimeInterval(10 * 60),
    end: interruptionStart.addingTimeInterval(20 * 60),
    segments: [
        TrackedSegment(
            startedAt: interruptionStart.addingTimeInterval(10 * 60),
            endedAt: interruptionStart.addingTimeInterval(20 * 60)
        )
    ]
)
precondition(interruptedBusiness.interruption(at: interruptionEnd) == 10 * 60)
precondition(
    interruptedBusiness.interruption(at: interruptionEnd, excluding: [recordedEntertainment]) == 0
)

let invalidSession = testSession(
    id: "invalid",
    category: "Business",
    start: wake.addingTimeInterval(60 * 60),
    end: wake.addingTimeInterval(60 * 60)
)
let invalidResult = MorningRoutineResolver.resolve(
    after: wake,
    sessions: [invalidSession],
    now: now
)
precondition(invalidResult.firstActivityAt == nil)

let stopwatchRoute = TimerWidgetRoute.url(for: .stopwatch)
let timerRoute = TimerWidgetRoute.url(for: .timer)
precondition(TimerWidgetRoute.timerMode(from: stopwatchRoute) == .stopwatch)
precondition(TimerWidgetRoute.timerMode(from: timerRoute) == .timer)
precondition(TimerWidgetRoute.timerMode(from: URL(string: "https://timer?mode=timer")!) == nil)
precondition(TimerWidgetRoute.timerMode(from: URL(string: "truth://timer?mode=unknown")!) == nil)
precondition(ActivityCategory.allCases.map(\.rawValue) == [
    "Business",
    "Studies",
    "Personal",
    "Family",
    "Entertainment",
    "Sleep"
])
precondition(ActivityCategory.orderedNames(from: [
    "Sleep",
    "Entertainment",
    "Family",
    "Personal",
    "Studies",
    "Business",
    "Other"
]) == [
    "Business",
    "Studies",
    "Personal",
    "Family",
    "Entertainment",
    "Sleep",
    "Other"
])
precondition(TimerClockFormatter.stopwatch(from: 0) == "00:00.00")
precondition(TimerClockFormatter.stopwatch(from: 4.88) == "00:04.88")
precondition(TimerClockFormatter.stopwatch(from: 65.71) == "01:05.71")
precondition(TimerClockFormatter.stopwatch(from: 3_600.07) == "01:00:00.07")
precondition(TimerClockFormatter.stopwatch(from: -1) == "00:00.00")
precondition(TimerClockFormatter.stopwatch(from: .infinity) == "00:00.00")
precondition(TimerClockFormatter.hoursAndMinutes(from: 59) == "0m")
precondition(TimerClockFormatter.hoursAndMinutes(from: 59 * 60 + 59) == "59m")
precondition(TimerClockFormatter.hoursAndMinutes(from: 3_600 + 5 * 60 + 59) == "1h 05m")
precondition(TimerClockFormatter.hoursAndMinutes(from: .infinity) == "0m")
let sessionOrderBase = Date(timeIntervalSince1970: 10_000)
let sessionOrderRecords = [
    TrackedSession(
        id: "middle",
        taskID: "shared-task",
        activity: "Work",
        category: "Business",
        startedAt: sessionOrderBase.addingTimeInterval(2)
    ),
    TrackedSession(
        id: "older",
        taskID: "shared-task",
        activity: "Work",
        category: "Business",
        startedAt: sessionOrderBase
    ),
    TrackedSession(
        id: "latest",
        taskID: "shared-task",
        activity: "Work",
        category: "Business",
        startedAt: sessionOrderBase.addingTimeInterval(3)
    )
]
precondition(!SessionDisplayOrder.shouldDisplayTaskMetrics(sessionCount: 1))
precondition(SessionDisplayOrder.shouldDisplayTaskMetrics(sessionCount: 2))
precondition(SessionDisplayOrder.shouldDisplayTaskMetrics(sessionCount: 3))
precondition(
    SessionDisplayOrder.prioritizing("older", among: sessionOrderRecords).map(\.id) ==
        ["older", "latest", "middle"]
)
precondition(
    SessionDisplayOrder.prioritizing("middle", among: sessionOrderRecords).map(\.id) ==
        ["middle", "latest", "older"]
)
precondition(
    SessionDisplayOrder.prioritizing("latest", among: sessionOrderRecords).map(\.id) ==
        ["latest", "middle", "older"]
)
let chronologicalSessionNumbers = SessionDisplayOrder.chronologicalNumbers(
    in: sessionOrderRecords
)
precondition(
    chronologicalSessionNumbers ==
        ["older": 1, "middle": 2, "latest": 3]
)
precondition(
    SessionDisplayOrder.prioritizing("older", among: sessionOrderRecords)
        .compactMap { chronologicalSessionNumbers[$0.id] } == [1, 3, 2]
)
let numberedTaskSessions = (1...5).map { number in
    TrackedSession(
        id: "session-\(number)",
        taskID: "numbered-task",
        activity: "Work",
        category: "Business",
        startedAt: sessionOrderBase.addingTimeInterval(TimeInterval(number))
    )
}
let taskSessionNumbers = SessionDisplayOrder.chronologicalNumbers(in: numberedTaskSessions)
let expectedDisplayedNumbers = [
    1: [1, 5, 4, 3, 2],
    2: [2, 5, 4, 3, 1],
    3: [3, 5, 4, 2, 1],
    4: [4, 5, 3, 2, 1],
    5: [5, 4, 3, 2, 1]
]
for (selectedNumber, expectedNumbers) in expectedDisplayedNumbers {
    let displayedNumbers = SessionDisplayOrder.prioritizing(
        "session-\(selectedNumber)",
        among: numberedTaskSessions
    )
    .compactMap { taskSessionNumbers[$0.id] }
    precondition(displayedNumbers == expectedNumbers)
}
let tiedSessions = [
    TrackedSession(
        id: "tie-b",
        taskID: "tied-task",
        activity: "Work",
        category: "Business",
        startedAt: sessionOrderBase
    ),
    TrackedSession(
        id: "tie-a",
        taskID: "tied-task",
        activity: "Work",
        category: "Business",
        startedAt: sessionOrderBase
    )
]
precondition(
    SessionDisplayOrder.chronologicalNumbers(in: tiedSessions) ==
        ["tie-a": 1, "tie-b": 2]
)
precondition(TimerClockFormatter.stopwatchSeconds(from: 4.88) == "0:04")
precondition(TimerClockFormatter.stopwatchSeconds(from: 65.71) == "1:05")
precondition(TimerClockFormatter.stopwatchSeconds(from: 23 * 60 + 32) == "23:32")
precondition(TimerClockFormatter.stopwatchSeconds(from: 3_599.99) == "59:59")
precondition(TimerClockFormatter.stopwatchSeconds(from: 3_600.07) == "1:00:00")
precondition(TimerClockFormatter.stopwatchSeconds(from: 1 * 3_600 + 32 * 60 + 9) == "1:32:09")
precondition(TimerClockFormatter.stopwatchSeconds(from: .infinity) == "0:00")
precondition(TimerClockFormatter.compactStopwatch(from: 4.88) == "0:04")
precondition(TimerClockFormatter.compactStopwatch(from: 65.71) == "1:05")
precondition(TimerClockFormatter.compactStopwatch(from: 3_600.07) == "1:00:00")
precondition(TimerClockFormatter.timerCountdown(from: 0) == "0:00")
precondition(TimerClockFormatter.timerCountdown(from: 63) == "1:03")
precondition(TimerClockFormatter.timerCountdown(from: 3_603) == "1:00:03")
precondition(TimerClockFormatter.timerDisplay(from: 1) == "0:01")
precondition(TimerClockFormatter.timerDisplay(from: 0) == "0:00")
precondition(TimerClockFormatter.timerDisplay(from: -31) == "+0:31")
precondition(TimerDisplayMode.displayMode(
    timerMode: .stopwatch,
    estimateSeconds: 10
) == .stopwatch)
precondition(TimerDisplayMode.displayMode(
    timerMode: .timer,
    estimateSeconds: 10
) == .countdown)
let oldEstimateSession = TrackedSession(
    id: "old-estimate",
    activity: "Writing",
    category: "Business",
    startedAt: Date(timeIntervalSince1970: 1_000),
    estimatedDurationSeconds: 120
)
let latestEstimateSession = TrackedSession(
    id: "latest-estimate",
    activity: "Writing",
    category: "Business",
    startedAt: Date(timeIntervalSince1970: 2_000),
    estimatedDurationSeconds: 300
)
let startActionSnapshot = TrackedSession(
    id: "queued-start",
    activity: "Writing",
    category: "Business",
    startedAt: Date(timeIntervalSince1970: 2_500)
)
let startAction = TimerSyncAction(
    id: "queued-start-action",
    type: .start,
    sessionID: startActionSnapshot.id,
    timestamp: startActionSnapshot.startedAt,
    sessionSnapshot: startActionSnapshot
)
let encodedStartAction = try! JSONEncoder().encode(startAction)
let decodedStartAction = try! JSONDecoder().decode(TimerSyncAction.self, from: encodedStartAction)
precondition(decodedStartAction.sessionSnapshot == startActionSnapshot)
let legacyStartActionData = Data(
    #"{"id":"legacy-action","type":"start","sessionID":"legacy-session","timestamp":0}"#.utf8
)
let legacyStartActionDecoder = JSONDecoder()
legacyStartActionDecoder.dateDecodingStrategy = .secondsSince1970
let legacyStartAction = try! legacyStartActionDecoder.decode(
    TimerSyncAction.self,
    from: legacyStartActionData
)
precondition(legacyStartAction.sessionSnapshot == nil)
precondition(TimerTaskEstimate.latest(from: [
    oldEstimateSession,
    latestEstimateSession
]) == 300)
let timerTimelineNow = Date(timeIntervalSince1970: 3_000)
let timerTimelineEnd = timerTimelineNow.addingTimeInterval(30)
precondition(
    !TimerCountdownTimeline.isEstimateReached(
        now: timerTimelineEnd.addingTimeInterval(-1),
        endDate: timerTimelineEnd
    )
)
precondition(
    TimerCountdownTimeline.isEstimateReached(
        now: timerTimelineEnd,
        endDate: timerTimelineEnd
    )
)
precondition(
    TimerCountdownTimeline.isEstimateReached(
        now: timerTimelineEnd.addingTimeInterval(1),
        endDate: timerTimelineEnd
    )
)
precondition(
    !TimerCountdownTimeline.isEstimateReached(elapsed: 29, duration: 30)
)
precondition(
    TimerCountdownTimeline.isEstimateReached(elapsed: 30, duration: 30)
)
precondition(
    TimerCountdownTimeline.isEstimateReached(elapsed: 31, duration: 30)
)
precondition(
    !TimerCountdownTimeline.isEstimateReached(elapsed: 30, duration: 0)
)
precondition(
    TimerCountdownTimeline.activityStaleDate(
        isPaused: false,
        countdownEndDate: timerTimelineEnd
    ) == timerTimelineEnd
)
precondition(
    TimerCountdownTimeline.activityStaleDate(
        isPaused: true,
        countdownEndDate: timerTimelineEnd
    ) == nil
)
precondition(
    TimerCountdownTimeline.activityStaleDate(
        isPaused: false,
        countdownEndDate: nil
    ) == nil
)
let timerSegmentStart = Date(timeIntervalSince1970: 1_000)
precondition(TimerClockFormatter.timerRemaining(
    duration: 60,
    elapsedBeforePause: 10,
    segmentStartedAt: timerSegmentStart,
    at: timerSegmentStart.addingTimeInterval(49)
) == 1)
precondition(TimerClockFormatter.timerRemaining(
    duration: 60,
    elapsedBeforePause: 10,
    segmentStartedAt: timerSegmentStart,
    at: timerSegmentStart.addingTimeInterval(50)
) == 0)
precondition(TimerClockFormatter.timerRemaining(
    duration: 60,
    elapsedBeforePause: 10,
    segmentStartedAt: timerSegmentStart,
    at: timerSegmentStart.addingTimeInterval(51)
) == -1)
let estimateStart = Date(timeIntervalSince1970: 2_000)
precondition(TimerClockFormatter.timerEstimateFireDate(
    duration: 5,
    elapsedBeforePause: 0,
    segmentStartedAt: estimateStart,
    now: estimateStart.addingTimeInterval(4)
) == estimateStart.addingTimeInterval(5))
precondition(TimerClockFormatter.timerEstimateFireDate(
    duration: 5,
    elapsedBeforePause: 2,
    segmentStartedAt: estimateStart,
    now: estimateStart
) == estimateStart.addingTimeInterval(3))
precondition(TimerClockFormatter.timerEstimateFireDate(
    duration: 5,
    elapsedBeforePause: 5,
    segmentStartedAt: estimateStart,
    now: estimateStart
) == nil)
precondition(TimerClockFormatter.timerEstimateFireDate(
    duration: 5,
    elapsedBeforePause: 0,
    segmentStartedAt: estimateStart,
    now: estimateStart.addingTimeInterval(5)
) == nil)
precondition(TimerClockFormatter.timerEstimateFireDate(
    duration: 5,
    elapsedBeforePause: 2,
    segmentStartedAt: estimateStart,
    now: estimateStart.addingTimeInterval(4)
) == nil)

var chartZoom = ChartZoomState()
let chartStart = 0.0
let chartEnd = 24 * 60 * 60.0
precondition(chartZoom.visibleDomain(
    start: chartStart,
    end: chartEnd,
    minimumSpan: 60
) == chartStart...chartEnd)

chartZoom.magnify(by: 4, start: chartStart, end: chartEnd, minimumSpan: 60)
let sixHourView = chartZoom.visibleDomain(start: chartStart, end: chartEnd, minimumSpan: 60)
precondition(abs((sixHourView.upperBound - sixHourView.lowerBound) - 6 * 60 * 60) < 0.001)

let panOrigin = chartZoom.offset
chartZoom.pan(
    by: -100,
    plotWidth: 200,
    originOffset: panOrigin,
    start: chartStart,
    end: chartEnd,
    minimumSpan: 60
)
precondition(chartZoom.offset > panOrigin)

chartZoom.magnify(by: 1_000_000, start: chartStart, end: chartEnd, minimumSpan: 60)
let minimumZoomView = chartZoom.visibleDomain(start: chartStart, end: chartEnd, minimumSpan: 60)
precondition(abs((minimumZoomView.upperBound - minimumZoomView.lowerBound) - 60) < 0.001)

chartZoom.reset()
precondition(!chartZoom.isZoomed)
precondition(chartZoom.visibleDomain(
    start: chartStart,
    end: chartEnd,
    minimumSpan: 60
) == chartStart...chartEnd)

let overnightSleep = SleepIntervalResolver.validInterval(
    start: testDate("2026-12-11T23:30:00+05:30"),
    end: testDate("2026-12-12T07:30:00+05:30")
)
precondition(overnightSleep?.duration == 8 * 60 * 60)
precondition(SleepIntervalResolver.validInterval(start: wake, end: nil) == nil)
precondition(SleepIntervalResolver.validInterval(start: wake, end: wake) == nil)
precondition(SleepIntervalResolver.validInterval(
    start: wake,
    end: wake.addingTimeInterval(24 * 60 * 60 + 1)
) == nil)

print("Timer routing and morning routine tests passed.")
