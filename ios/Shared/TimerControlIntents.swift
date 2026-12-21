import ActivityKit
import AlarmKit
import AppIntents
import Foundation
import SwiftUI
import UserNotifications

enum TimerAlarmStyle: String, CaseIterable, Codable, Hashable, Identifiable {
    case vibration
    case clock
    case bell
    case digital
    case chime
    case radar
    case marimba
    case glass
    case piano
    case pulse
    case woodblock
    case vibrationTwo
    case softTwo
    case seaTwo
    case sirenTwo
    case aurora
    case beacon
    case breeze
    case cascade
    case echo
    case flare
    case harp
    case meadow
    case orbit
    case sparkle
    case triumph
    case zen
    case crystal
    case dawn
    case tempo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vibration:
            return "Vibration"
        case .vibrationTwo:
            return "Vibration 2"
        case .clock:
            return "Hard clock sound"
        case .seaTwo:
            return "Sea"
        case .bell:
            return "Bell"
        case .digital:
            return "Digital"
        case .chime:
            return "Chime"
        case .radar:
            return "Radar"
        case .marimba:
            return "Marimba"
        case .glass:
            return "Glass"
        case .piano:
            return "Piano"
        case .pulse:
            return "Pulse"
        case .sirenTwo:
            return "Siren"
        case .woodblock:
            return "Woodblock"
        case .softTwo:
            return "Soft"
        case .aurora:
            return "Aurora"
        case .beacon:
            return "Beacon"
        case .breeze:
            return "Breeze"
        case .cascade:
            return "Cascade"
        case .echo:
            return "Echo"
        case .flare:
            return "Flare"
        case .harp:
            return "Harp"
        case .meadow:
            return "Meadow"
        case .orbit:
            return "Orbit"
        case .sparkle:
            return "Sparkle"
        case .triumph:
            return "Triumph"
        case .zen:
            return "Zen"
        case .crystal:
            return "Crystal"
        case .dawn:
            return "Dawn"
        case .tempo:
            return "Tempo"
        }
    }

    var soundFileName: String? {
        switch self {
        case .vibration:
            return nil
        case .vibrationTwo:
            return nil
        case .clock:
            return "TimerClockAlarm.wav"
        case .seaTwo:
            return "TimerSeaTwoAlarm.wav"
        case .bell:
            return "TimerBellAlarm.wav"
        case .digital:
            return "TimerDigitalAlarm.wav"
        case .chime:
            return "TimerChimeAlarm.wav"
        case .radar:
            return "TimerRadarAlarm.wav"
        case .marimba:
            return "TimerMarimbaAlarm.wav"
        case .glass:
            return "TimerGlassAlarm.wav"
        case .piano:
            return "TimerPianoAlarm.wav"
        case .pulse:
            return "TimerPulseAlarm.wav"
        case .sirenTwo:
            return "TimerSirenTwoAlarm.wav"
        case .woodblock:
            return "TimerWoodblockAlarm.wav"
        case .softTwo:
            return "TimerSoftTwoAlarm.wav"
        case .aurora:
            return "TimerAuroraAlarm.wav"
        case .beacon:
            return "TimerBeaconAlarm.wav"
        case .breeze:
            return "TimerBreezeAlarm.wav"
        case .cascade:
            return "TimerCascadeAlarm.wav"
        case .echo:
            return "TimerEchoAlarm.wav"
        case .flare:
            return "TimerFlareAlarm.wav"
        case .harp:
            return "TimerHarpAlarm.wav"
        case .meadow:
            return "TimerMeadowAlarm.wav"
        case .orbit:
            return "TimerOrbitAlarm.wav"
        case .sparkle:
            return "TimerSparkleAlarm.wav"
        case .triumph:
            return "TimerTriumphAlarm.wav"
        case .zen:
            return "TimerZenAlarm.wav"
        case .crystal:
            return "TimerCrystalAlarm.wav"
        case .dawn:
            return "TimerDawnAlarm.wav"
        case .tempo:
            return "TimerTempoAlarm.wav"
        }
    }

    var notificationSoundFileName: String? {
        switch self {
        case .vibration:
            return nil
        case .vibrationTwo:
            return nil
        case .clock:
            return "TimerClockAlarmNotification.wav"
        case .seaTwo:
            return "TimerSeaTwoAlarmNotification.wav"
        case .bell:
            return "TimerBellAlarmNotification.wav"
        case .digital:
            return "TimerDigitalAlarmNotification.wav"
        case .chime:
            return "TimerChimeAlarmNotification.wav"
        case .radar:
            return "TimerRadarAlarmNotification.wav"
        case .marimba:
            return "TimerMarimbaAlarmNotification.wav"
        case .glass:
            return "TimerGlassAlarmNotification.wav"
        case .piano:
            return "TimerPianoAlarmNotification.wav"
        case .pulse:
            return "TimerPulseAlarmNotification.wav"
        case .sirenTwo:
            return "TimerSirenTwoAlarmNotification.wav"
        case .woodblock:
            return "TimerWoodblockAlarmNotification.wav"
        case .softTwo:
            return "TimerSoftTwoAlarmNotification.wav"
        case .aurora:
            return "TimerAuroraAlarmNotification.wav"
        case .beacon:
            return "TimerBeaconAlarmNotification.wav"
        case .breeze:
            return "TimerBreezeAlarmNotification.wav"
        case .cascade:
            return "TimerCascadeAlarmNotification.wav"
        case .echo:
            return "TimerEchoAlarmNotification.wav"
        case .flare:
            return "TimerFlareAlarmNotification.wav"
        case .harp:
            return "TimerHarpAlarmNotification.wav"
        case .meadow:
            return "TimerMeadowAlarmNotification.wav"
        case .orbit:
            return "TimerOrbitAlarmNotification.wav"
        case .sparkle:
            return "TimerSparkleAlarmNotification.wav"
        case .triumph:
            return "TimerTriumphAlarmNotification.wav"
        case .zen:
            return "TimerZenAlarmNotification.wav"
        case .crystal:
            return "TimerCrystalAlarmNotification.wav"
        case .dawn:
            return "TimerDawnAlarmNotification.wav"
        case .tempo:
            return "TimerTempoAlarmNotification.wav"
        }
    }

    var alarmKitSoundFileName: String? {
        switch self {
        case .vibration:
            return "TimerVibrationAlarm.wav"
        case .vibrationTwo:
            return "TimerVibrationTwoAlarm.wav"
        case .clock, .bell, .digital, .chime, .radar, .marimba,
             .glass, .piano, .pulse, .woodblock, .softTwo, .seaTwo,
             .sirenTwo, .aurora, .beacon, .breeze, .cascade, .echo, .flare,
             .harp, .meadow, .orbit, .sparkle, .triumph, .zen, .crystal,
             .dawn, .tempo:
            return notificationSoundFileName
        }
    }

    var usesVibration: Bool {
        self == .vibration || self == .vibrationTwo
    }

    var hapticInterval: TimeInterval {
        self == .vibrationTwo ? 0.8 : 1.5
    }
}

enum TimerAlarmNotifications {
    static let alarmStyleKey = "timerAlarmStyle"
    static let alarmStyleOrderKey = "timerAlarmStyleOrder"
    static let deletedAlarmStylesKey = "deletedAlarmStyles"
    private static let alarmKitScheduleKeyPrefix = "timerAlarmKitScheduled."
    static var selectedStyle: TimerAlarmStyle {
        UserDefaults.standard.string(forKey: alarmStyleKey)
            .flatMap(TimerAlarmStyle.init(rawValue:)) ?? .vibration
    }

    static var orderedStyles: [TimerAlarmStyle] {
        let deletedStyles = self.deletedStyles
        let savedValues = UserDefaults.standard.string(forKey: alarmStyleOrderKey)?
            .split(separator: ",")
            .compactMap { TimerAlarmStyle(rawValue: String($0)) } ?? []
        var seen = Set<TimerAlarmStyle>()
        let saved = savedValues.filter {
            !deletedStyles.contains($0) && seen.insert($0).inserted
        }
        let remaining = availableStyles.filter { seen.insert($0).inserted }
        return saved + remaining
    }

    static func saveStyleOrder(_ styles: [TimerAlarmStyle]) {
        var seen = Set<TimerAlarmStyle>()
        let ordered = styles.filter { seen.insert($0).inserted }
            + availableStyles.filter { !seen.contains($0) }
        UserDefaults.standard.set(
            ordered.map(\.rawValue).joined(separator: ","),
            forKey: alarmStyleOrderKey
        )
    }

    static func removeStyle(_ style: TimerAlarmStyle) {
        var deleted = deletedStyles
        deleted.insert(style)
        UserDefaults.standard.set(
            deleted.map(\.rawValue).sorted().joined(separator: ","),
            forKey: deletedAlarmStylesKey
        )
    }

    private static var availableStyles: [TimerAlarmStyle] {
        TimerAlarmStyle.allCases.filter { !deletedStyles.contains($0) }
    }

    private static var deletedStyles: Set<TimerAlarmStyle> {
        Set(
            UserDefaults.standard.string(forKey: deletedAlarmStylesKey)?
                .split(separator: ",")
                .compactMap { TimerAlarmStyle(rawValue: String($0)) } ?? []
        )
    }

    @MainActor
    static func schedule(
        for session: TrackedSession,
        style requestedStyle: TimerAlarmStyle? = nil
    ) async -> TimerAlarmNotificationScheduleResult {
        guard let fireDate = estimatedFireDate(for: session) else {
            if let message = cancel(sessionID: session.id) {
                return .failed(message)
            }
            return .notScheduled
        }

        do {
            guard try activeSessionStillMatches(
                sessionID: session.id,
                expectedFireDate: fireDate
            ) else {
                return .notScheduled
            }
        } catch {
            return .failed("The timer alarm could not verify the active session: \(error.localizedDescription)")
        }

        if let message = cancel(sessionID: session.id) {
            return .failed(message)
        }

        let style = requestedStyle ?? selectedStyle
        if style.usesVibration {
            guard #available(iOS 26.0, *) else {
                return .failed(
                    "Background vibration-style buzz alarms require AlarmKit on iOS 26 or later. " +
                        "Vibration still works while Truth is open."
                )
            }
            do {
                if try await scheduleAlarmKit(
                    session: session,
                    fireDate: fireDate,
                    style: style
                ) {
                    return .alarmKitScheduled
                }
                return .failed(
                    "Allow AlarmKit for Truth to use the vibration-style buzz in the background. " +
                        "Vibration still works while Truth is open."
                )
            } catch {
                return .failed(
                    "The background vibration-style buzz could not be scheduled: " +
                        error.localizedDescription
                )
            }
        }

        var alarmKitFallbackReason: String?
        if style.notificationSoundFileName != nil {
            if #available(iOS 26.0, *) {
                do {
                    if try await scheduleAlarmKit(
                        session: session,
                        fireDate: fireDate,
                        style: style
                    ) {
                        return .alarmKitScheduled
                    }
                    alarmKitFallbackReason =
                        "AlarmKit permission is off. A standard notification was scheduled; Silent Mode or Focus may silence it."
                } catch {
                    alarmKitFallbackReason =
                        "AlarmKit could not schedule this alarm: \(error.localizedDescription). A standard notification was scheduled; Silent Mode or Focus may silence it."
                }
            } else {
                alarmKitFallbackReason =
                    "AlarmKit requires iOS 26 or later. A standard notification was scheduled; Silent Mode or Focus may silence it."
            }
        }

        let center = UNUserNotificationCenter.current()
        var authorizationError: String?
        let initialSettings = await center.notificationSettings()
        if initialSettings.authorizationStatus == .notDetermined {
            do {
                _ = try await center.requestAuthorization(options: [.alert, .sound])
            } catch {
                authorizationError = error.localizedDescription
            }
        }

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus != .denied else {
            return .failed(
                "Enable notifications for Truth to receive the timer alarm in the background."
            )
        }

        let soundIsAllowed = settings.soundSetting == .enabled
        var fallbackReason = authorizationError ?? alarmKitFallbackReason

        if soundIsAllowed {
            do {
                try await center.add(
                    notificationRequest(
                        for: session,
                        fireDate: fireDate,
                        style: style,
                        includesText: true
                    )
                )
                return alarmKitFallbackReason.map(TimerAlarmNotificationScheduleResult.visibleFallback)
                    ?? .visibleDiagnostic
            } catch {
                fallbackReason = error.localizedDescription
            }
        } else {
            fallbackReason = "Sound notifications are disabled for Truth in iPhone Settings."
        }
        let fallbackNotice: String
        if let alarmKitFallbackReason {
            fallbackNotice = alarmKitFallbackReason
        } else if !soundIsAllowed {
            fallbackNotice =
                "Sound notifications are disabled for Truth. A visible text notification will be used, but its sound may be suppressed."
        } else {
            fallbackNotice =
                "The sound-only alert could not be scheduled. A visible notification with the selected sound will be used."
        }

        guard settings.alertSetting == .enabled else {
            return .failed(
                "\(fallbackReason ?? "The sound-only alarm could not be scheduled.") " +
                    "Allow notifications to use the visible text fallback."
            )
        }

        do {
            guard try activeSessionStillMatches(
                sessionID: session.id,
                expectedFireDate: fireDate
            ) else {
                return .notScheduled
            }
            try await center.add(
                notificationRequest(
                    for: session,
                    fireDate: fireDate,
                    style: style,
                    includesText: true
                )
            )
            return .visibleFallback(fallbackNotice)
        } catch {
            do {
                guard try activeSessionStillMatches(
                    sessionID: session.id,
                    expectedFireDate: fireDate
                ) else {
                    return .notScheduled
                }
                try await center.add(
                    notificationRequest(
                        for: session,
                        fireDate: fireDate,
                        style: style,
                        includesText: true,
                        usesDefaultSound: true
                    )
                )
                return .visibleFallback(fallbackNotice)
            } catch {
                return .failed(
                    "The timer alarm and its text fallback could not be scheduled: " +
                        error.localizedDescription
                )
            }
        }
    }

    @MainActor
    static func cancel(sessionID: String) -> String? {
        let identifiers = [
            identifier(for: sessionID),
            backgroundHandoffIdentifier(for: sessionID)
        ]
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)

        if #available(iOS 26.0, *),
           let alarmID = UUID(uuidString: sessionID) {
            do {
                if let alarm = try AlarmManager.shared.alarms.first(where: { $0.id == alarmID }) {
                    if alarm.state == .alerting {
                        try AlarmManager.shared.stop(id: alarmID)
                    } else {
                        try AlarmManager.shared.cancel(id: alarmID)
                    }
                }
            } catch {
                return "The scheduled iPhone alarm could not be cancelled: \(error.localizedDescription)"
            }
        }
        UserDefaults.standard.removeObject(forKey: alarmKitScheduleKey(sessionID: sessionID))
        return nil
    }

    static func wasAlarmKitScheduled(sessionID: String) -> Bool {
        UserDefaults.standard.bool(forKey: alarmKitScheduleKey(sessionID: sessionID))
    }

    @MainActor
    static func hasScheduledAlarm(sessionID: String) async throws -> Bool {
        if try hasAlarmKitAlarm(sessionID: sessionID) {
            return true
        }

        let identifiers = Set([
            identifier(for: sessionID),
            backgroundHandoffIdentifier(for: sessionID)
        ])
        let center = UNUserNotificationCenter.current()
        let pendingRequests = await center.pendingNotificationRequests()
        if pendingRequests.contains(where: { identifiers.contains($0.identifier) }) {
            return true
        }
        let deliveredNotifications = await center.deliveredNotifications()
        return deliveredNotifications.contains {
            identifiers.contains($0.request.identifier)
        }
    }

    static func identifier(for sessionID: String) -> String {
        "timer-alarm-\(sessionID)"
    }

    static func backgroundHandoffIdentifier(for sessionID: String) -> String {
        "timer-alarm-background-\(sessionID)"
    }

    @MainActor
    static func scheduleBackgroundHandoff(
        for session: TrackedSession,
        style: TimerAlarmStyle
    ) async -> TimerAlarmNotificationScheduleResult {
        guard let expectedFireDate = estimatedFireDate(for: session) else {
            return .notScheduled
        }
        if #available(iOS 26.0, *) {
            do {
                if try hasAlarmKitAlarm(sessionID: session.id) {
                    return .alarmKitScheduled
                }
            } catch {
                return .failed(
                    "The scheduled iPhone alarm could not be checked: " +
                        error.localizedDescription
                )
            }
        }
        if style.usesVibration {
            guard #available(iOS 26.0, *) else {
                return .failed(
                    "Background vibration-style buzz alarms require AlarmKit on iOS 26 or later."
                )
            }
            do {
                guard try activeSessionStillMatches(
                    sessionID: session.id,
                    expectedFireDate: expectedFireDate
                ) else {
                    return .notScheduled
                }
                if try await scheduleAlarmKit(
                    session: session,
                    fireDate: expectedFireDate,
                    style: style
                ) {
                    return .alarmKitScheduled
                }
                return .failed(
                    "Allow AlarmKit for Truth to use the vibration-style buzz in the background."
                )
            } catch {
                return .failed(
                    "The background vibration-style buzz could not be scheduled: " +
                        error.localizedDescription
                )
            }
        }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus != .denied,
              settings.authorizationStatus != .notDetermined else {
            return .failed(
                "Enable notifications for Truth to keep the timer alarm sounding in the background."
            )
        }
        guard settings.alertSetting == .enabled || settings.soundSetting == .enabled else {
            return .failed(
                "Enable alerts or sounds for Truth to keep the timer alarm sounding in the background."
            )
        }

        do {
            guard try activeSessionStillMatches(
                sessionID: session.id,
                expectedFireDate: expectedFireDate
            ) else {
                return .notScheduled
            }
        } catch {
            return .failed(
                "The background timer alarm could not verify the active session: " +
                    error.localizedDescription
            )
        }

        let handoffID = backgroundHandoffIdentifier(for: session.id)
        let handoffDate = Date()
        center.removePendingNotificationRequests(withIdentifiers: [handoffID])
        center.removeDeliveredNotifications(withIdentifiers: [handoffID])

        if style.notificationSoundFileName != nil,
           settings.soundSetting == .enabled {
            do {
                try await center.add(
                    notificationRequest(
                        for: session,
                        fireDate: handoffDate,
                        style: style,
                        includesText: true,
                        identifier: handoffID
                    )
                )
            } catch {
                return await scheduleBackgroundTextFallback(
                    for: session,
                    expectedFireDate: expectedFireDate,
                    handoffDate: handoffDate,
                    handoffID: handoffID,
                    center: center,
                    settings: settings,
                    soundError: error.localizedDescription
                )
            }
            return finishBackgroundHandoff(
                sessionID: session.id,
                expectedFireDate: expectedFireDate,
                handoffID: handoffID,
                center: center
            ) ?? .visibleDiagnostic
        }

        return await scheduleBackgroundTextFallback(
            for: session,
            expectedFireDate: expectedFireDate,
            handoffDate: handoffDate,
            handoffID: handoffID,
            center: center,
            settings: settings,
            soundError: nil
        )
    }

    private static func scheduleBackgroundTextFallback(
        for session: TrackedSession,
        expectedFireDate: Date,
        handoffDate: Date,
        handoffID: String,
        center: UNUserNotificationCenter,
        settings: UNNotificationSettings,
        soundError: String?
    ) async -> TimerAlarmNotificationScheduleResult {
        guard settings.alertSetting == .enabled ||
              (soundError != nil && settings.soundSetting == .enabled) else {
            return .failed(
                soundError ??
                    "Enable alerts for Truth to keep the timer notification visible in the background."
            )
        }

        do {
            guard try activeSessionStillMatches(
                sessionID: session.id,
                expectedFireDate: expectedFireDate
            ) else {
                return .notScheduled
            }
            try await center.add(
                notificationRequest(
                    for: session,
                    fireDate: handoffDate,
                    style: .vibration,
                    includesText: true,
                    usesDefaultSound: soundError != nil && settings.soundSetting == .enabled,
                    identifier: handoffID
                )
            )
            return finishBackgroundHandoff(
                sessionID: session.id,
                expectedFireDate: expectedFireDate,
                handoffID: handoffID,
                center: center
            ) ?? .visibleFallback(
                soundError == nil
                    ? "The background timer alert will be visible without a sound."
                    : "The background timer alert will use the iPhone's default notification sound."
            )
        } catch {
            return .failed(
                "The background timer alert could not be scheduled: " +
                    error.localizedDescription
            )
        }
    }

    private static func finishBackgroundHandoff(
        sessionID: String,
        expectedFireDate: Date,
        handoffID: String,
        center: UNUserNotificationCenter
    ) -> TimerAlarmNotificationScheduleResult? {
        do {
            guard try activeSessionStillMatches(
                sessionID: sessionID,
                expectedFireDate: expectedFireDate
            ) else {
                center.removePendingNotificationRequests(withIdentifiers: [handoffID])
                center.removeDeliveredNotifications(withIdentifiers: [handoffID])
                return .notScheduled
            }
        } catch {
            center.removePendingNotificationRequests(withIdentifiers: [handoffID])
            center.removeDeliveredNotifications(withIdentifiers: [handoffID])
            return .failed(
                "The background timer alarm could not verify the active session: " +
                    error.localizedDescription
            )
        }

        let originalID = identifier(for: sessionID)
        center.removePendingNotificationRequests(withIdentifiers: [originalID])
        center.removeDeliveredNotifications(withIdentifiers: [originalID])
        return nil
    }

    private static func estimatedFireDate(for session: TrackedSession) -> Date? {
        guard !session.isPaused,
              let estimate = session.estimatedDurationSeconds else {
            return nil
        }
        let currentSegmentStart = session.segments.last(where: { $0.endedAt == nil })?.startedAt
            ?? session.lastResumedAt
            ?? session.startedAt
        return TimerClockFormatter.timerEstimateFireDate(
            duration: TimeInterval(estimate),
            elapsedBeforePause: session.elapsedBeforePause,
            segmentStartedAt: currentSegmentStart,
            now: Date()
        )
    }

    @MainActor
    static func hasAlarmKitAlarm(sessionID: String) throws -> Bool {
        guard #available(iOS 26.0, *),
              let alarmID = UUID(uuidString: sessionID) else {
            return false
        }
        return try AlarmManager.shared.alarms.contains(where: { $0.id == alarmID })
    }

    @MainActor
    @available(iOS 26.0, *)
    private static func scheduleAlarmKit(
        session: TrackedSession,
        fireDate: Date,
        style: TimerAlarmStyle
    ) async throws -> Bool {
        let manager = AlarmManager.shared
        let authorizationState: AlarmManager.AuthorizationState
        if manager.authorizationState == .notDetermined {
            authorizationState = try await manager.requestAuthorization()
        } else {
            authorizationState = manager.authorizationState
        }
        guard authorizationState == .authorized else {
            return false
        }
        guard let alarmID = UUID(uuidString: session.id) else {
            throw TimerAlarmNotificationError(
                message: "This timer has an invalid identifier for an iPhone alarm."
            )
        }

        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: "Estimate reached")
        } else {
            alert = AlarmPresentation.Alert(
                title: "Estimate reached",
                stopButton: AlarmButton(
                    text: "Stop",
                    textColor: .white,
                    systemImageName: "stop.fill"
                )
            )
        }
        let presentation = AlarmPresentation(
            alert: alert,
            countdown: nil,
            paused: nil
        )
        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: TimerAlarmMetadata(),
            tintColor: Color.blue
        )
        let sound: AlertConfiguration.AlertSound
        if let fileName = style.alarmKitSoundFileName {
            sound = .named(fileName)
        } else {
            sound = .default
        }
        let configuration = AlarmManager.AlarmConfiguration.alarm(
            schedule: .fixed(max(fireDate, Date().addingTimeInterval(1))),
            attributes: attributes,
            sound: sound
        )
        _ = try await manager.schedule(id: alarmID, configuration: configuration)
        UserDefaults.standard.set(
            true,
            forKey: alarmKitScheduleKey(sessionID: session.id)
        )
        return true
    }

    private static func alarmKitScheduleKey(sessionID: String) -> String {
        alarmKitScheduleKeyPrefix + sessionID.lowercased()
    }

    private static func activeSessionStillMatches(
        sessionID: String,
        expectedFireDate: Date
    ) throws -> Bool {
        guard let session = try TimerPersistence.loadActiveSession(),
              session.id == sessionID,
              !session.isPaused,
              session.estimatedDurationSeconds != nil,
              let currentFireDate = estimatedFireDate(for: session) else {
            return false
        }
        return abs(currentFireDate.timeIntervalSince(expectedFireDate)) < 0.1
    }

    private static func notificationRequest(
        for session: TrackedSession,
        fireDate: Date,
        style: TimerAlarmStyle,
        includesText: Bool,
        usesDefaultSound: Bool = false,
        identifier notificationIdentifier: String? = nil
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        if includesText {
            content.title = "Estimate reached"
            content.body = "Your estimated time for \(session.activity) is complete."
        }
        if usesDefaultSound {
            content.sound = .default
        } else if let fileName = style.notificationSoundFileName {
            content.sound = UNNotificationSound(
                named: UNNotificationSoundName(rawValue: fileName)
            )
        }
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, fireDate.timeIntervalSinceNow),
            repeats: false
        )
        return UNNotificationRequest(
            identifier: notificationIdentifier ?? identifier(for: session.id),
            content: content,
            trigger: trigger
        )
    }
}

enum TimerAlarmNotificationScheduleResult {
    case notScheduled
    case alarmKitScheduled
    case visibleDiagnostic
    case visibleFallback(String)
    case failed(String)

    var failureMessage: String? {
        guard case .failed(let message) = self else { return nil }
        return message
    }

    var noticeMessage: String? {
        switch self {
        case .visibleFallback(let message), .failed(let message):
            return message
        case .notScheduled, .alarmKitScheduled, .visibleDiagnostic:
            return nil
        }
    }
}

private struct TimerAlarmMetadata: AlarmMetadata {}

struct TimerActivityToggleResult {
    let session: TrackedSession
    let notificationResult: TimerAlarmNotificationScheduleResult
}

struct TimerActivityStopResult {
    let session: TrackedSession
    let alarmCancellationMessage: String?
}

private struct TimerAlarmNotificationError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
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
        activity: Activity<TimerActivityAttributes>?,
        at now: Date = Date(),
        preserveAlarm: Bool = false
    ) async throws -> TimerActivityToggleResult {
        var session: TrackedSession
        let storedActiveSession = try TimerPersistence.loadActiveSession()
        if let storedActiveSession,
           UUID(uuidString: storedActiveSession.id) == sessionID {
            session = storedActiveSession
        } else {
            let storedSessions = try TimerPersistence.loadSessions()
            guard let pausedSession = storedSessions.first(where: {
                UUID(uuidString: $0.id) == sessionID && $0.isPaused && $0.endedAt == nil
            }) else {
                throw TimerPersistenceError.activeSessionNotFound
            }
            session = pausedSession
        }
        guard UUID(uuidString: session.id) == sessionID else {
            throw TimerPersistenceError.activeSessionNotFound
        }

        let previousTaskWork = try TimerPersistence.loadSessions()
            .filter { $0.id != session.id && $0.taskIdentifier == session.taskIdentifier }
            .reduce(0.0) { $0 + $1.elapsed(at: $1.endedAt ?? now) }
        let taskElapsedAtNow = previousTaskWork + session.elapsed(at: now)
        let state: TimerActivityAttributes.ContentState
        let alarmStyle = activity?.content.state.alarmStyle ??
            TimerAlarmNotifications.selectedStyle
        var notificationResult: TimerAlarmNotificationScheduleResult = .notScheduled
        let duration = timerDurationSeconds(for: session)
        if session.isPaused {
            if !session.segments.isEmpty {
                session.segments.append(TrackedSegment(startedAt: now))
            }
            session.pausedAt = nil
            session.lastResumedAt = now
            state = TimerActivityAttributes.ContentState(
                isPaused: false,
                elapsedBeforePause: session.elapsedBeforePause,
                taskElapsedBeforePause: taskElapsedAtNow,
                segmentStartedAt: now,
                timerDurationSeconds: duration,
                countdownEndDate: countdownEndDate(for: session, resumingAt: now),
                isOvertime: duration.map {
                    TimerCountdownTimeline.isEstimateReached(
                        elapsed: session.elapsedBeforePause,
                        duration: $0
                    )
                } ?? false,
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
                taskElapsedBeforePause: taskElapsedAtNow,
                segmentStartedAt: now,
                timerDurationSeconds: duration,
                isOvertime: duration.map {
                    TimerCountdownTimeline.isEstimateReached(
                        elapsed: session.elapsedBeforePause,
                        duration: $0
                    )
                } ?? false,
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
        if !session.isPaused {
            let storedSessions = try TimerPersistence.loadSessions()
                .filter { $0.id != session.id }
            UserDefaults.standard.set(
                try JSONEncoder().encode(storedSessions),
                forKey: TimerPersistence.sessionsKey
            )
        }
        if !preserveAlarm {
            if let message = TimerAlarmNotifications.cancel(sessionID: session.id) {
                notificationResult = .failed(message)
            }
        }
        if let activity {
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
        return TimerActivityToggleResult(
            session: session,
            notificationResult: notificationResult
        )
    }

    static func stop(
        sessionID: UUID,
        activity: Activity<TimerActivityAttributes>?
    ) async throws -> TimerActivityStopResult {
        let now = Date()
        let completedSession = try TimerPersistence.completeActiveSession(id: sessionID, at: now)
        if let activity {
            let previousTaskWork = try TimerPersistence.loadSessions()
                .filter {
                    $0.id != completedSession.id &&
                        $0.taskIdentifier == completedSession.taskIdentifier
                }
                .reduce(0.0) { $0 + $1.elapsed(at: $1.endedAt ?? now) }
            let finalState = TimerActivityAttributes.ContentState(
                isPaused: true,
                elapsedBeforePause: completedSession.duration,
                taskElapsedBeforePause: previousTaskWork + completedSession.duration,
                segmentStartedAt: now,
                timerDurationSeconds: timerDurationSeconds(for: completedSession)
            )
            await activity.end(
                ActivityContent(state: finalState, staleDate: nil),
                dismissalPolicy: .immediate
            )
        }
        let alarmCancellationMessage = TimerAlarmNotifications.cancel(
            sessionID: completedSession.id
        )
        return TimerActivityStopResult(
            session: completedSession,
            alarmCancellationMessage: alarmCancellationMessage
        )
    }

    static func setPaused(activityID: String, isPaused: Bool) async throws {
        let activity = try findActivity(id: activityID)
        guard let sessionID = activity.attributes.sessionID else {
            throw TimerActivityControlError.sessionIdentifierMissing
        }
        guard let session = try TimerPersistence.loadActiveSession(),
              UUID(uuidString: session.id) == sessionID else {
            throw TimerPersistenceError.activeSessionNotFound
        }
        guard session.isPaused != isPaused else { return }

        let result = try await togglePause(sessionID: sessionID, activity: activity)
        if let message = result.notificationResult.failureMessage {
            throw TimerAlarmNotificationError(message: message)
        }
    }

    static func stop(activityID: String) async throws {
        let activity = try findActivity(id: activityID)
        guard let sessionID = activity.attributes.sessionID else {
            throw TimerActivityControlError.sessionIdentifierMissing
        }
        let result = try await stop(sessionID: sessionID, activity: activity)
        if let message = result.alarmCancellationMessage {
            throw TimerAlarmNotificationError(message: message)
        }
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
struct SetTimerPauseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pause or resume timer"

    @Parameter(title: "Activity ID")
    var activityID: String
    @Parameter(title: "Paused")
    var isPaused: Bool

    init() {
        activityID = ""
        isPaused = false
    }

    init(activityID: String, isPaused: Bool) {
        self.activityID = activityID
        self.isPaused = isPaused
    }

    func perform() async throws -> some IntentResult {
        try await TimerActivityController.setPaused(
            activityID: activityID,
            isPaused: isPaused
        )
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
