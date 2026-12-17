import AVFoundation
import AlarmKit
import Combine
import Foundation
import UIKit
import UserNotifications

@MainActor
final class TimerAlarmService: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = TimerAlarmService()
    private static let completionAlertSessionIDKey = "timerCompletionAlertHandledSessionID"

    @Published private(set) var isAlertPlaying = false
    @Published private(set) var playbackError: String?

    private let notificationCenter = UNUserNotificationCenter.current()
    private var player: AVAudioPlayer?
    private var audioSessionIsActive = false
    private var activeNotificationID: String?
    private var activeSessionID: String?
    private var hapticWorkItems: [DispatchWorkItem] = []
    private var repeatingHapticTask: Task<Void, Never>?
    private var alarmUpdatesTask: Task<Void, Never>?
    private var outputVolumeObservation: NSKeyValueObservation?
    private var isConfigured = false

    private override init() {
        super.init()
    }

    func configure() {
        guard !isConfigured else { return }
        isConfigured = true
        notificationCenter.delegate = nil
        if #available(iOS 26.0, *) {
            observeAlarmKitUpdates()
        }
        observeOutputVolumeChanges()
    }

    private func observeOutputVolumeChanges() {
        outputVolumeObservation = AVAudioSession.sharedInstance().observe(
            \.outputVolume,
            options: [.old, .new]
        ) { [weak self] _, change in
            guard let oldVolume = change.oldValue,
                  let newVolume = change.newValue,
                  newVolume < oldVolume else {
                return
            }
            Task { @MainActor [weak self] in
                self?.stopAlertForVolumeDecrease()
            }
        }
    }

    @available(iOS 26.0, *)
    private func observeAlarmKitUpdates() {
        alarmUpdatesTask = Task { [weak self] in
            for await alarms in AlarmManager.shared.alarmUpdates {
                guard !Task.isCancelled, let self else { return }
                self.stopAlertIfAlarmKitWasDismissed(from: alarms)
            }
        }
    }

    private func stopAlertForVolumeDecrease() {
        let session: TrackedSession
        do {
            guard let activeSession = try TimerPersistence.loadActiveSession() else { return }
            session = activeSession
        } catch {
            playbackError =
                "The running timer could not be checked after a volume change: " +
                    error.localizedDescription
            return
        }

        var alarmIsAlerting = false
        if #available(iOS 26.0, *),
           let alarmID = UUID(uuidString: session.id) {
            do {
                alarmIsAlerting = try AlarmManager.shared.alarms.contains {
                    $0.id == alarmID && $0.state == .alerting
                }
            } catch {
                playbackError =
                    "The scheduled iPhone alarm could not be checked after a volume change: " +
                        error.localizedDescription
                return
            }
        }

        let foregroundAlertIsPlaying = activeSessionID == session.id && isAlertPlaying
        guard alarmIsAlerting || foregroundAlertIsPlaying else { return }

        stopAlert(cancelScheduledAlarm: false)
        if let message = TimerAlarmNotifications.cancel(sessionID: session.id) {
            playbackError = message
        }
    }

    func stopAlert(cancelScheduledAlarm: Bool = true) {
        hapticWorkItems.forEach { $0.cancel() }
        hapticWorkItems.removeAll()
        repeatingHapticTask?.cancel()
        repeatingHapticTask = nil
        player?.stop()
        player = nil
        if let activeNotificationID {
            notificationCenter.removeDeliveredNotifications(withIdentifiers: [activeNotificationID])
            notificationCenter.removePendingNotificationRequests(withIdentifiers: [activeNotificationID])
        }
        if cancelScheduledAlarm, let activeSessionID,
           let message = TimerAlarmNotifications.cancel(sessionID: activeSessionID) {
            playbackError = message
        }
        activeNotificationID = nil
        activeSessionID = nil
        isAlertPlaying = false
        if audioSessionIsActive {
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                audioSessionIsActive = false
            } catch {
                playbackError = "The alarm audio session could not be closed: \(error.localizedDescription)"
            }
        }
    }

    func clearPlaybackError() {
        playbackError = nil
    }

    @available(iOS 26.0, *)
    private func stopAlertIfAlarmKitWasDismissed(from alarms: [Alarm]) {
        do {
            guard let session = try TimerPersistence.loadActiveSession(),
                  let alarmID = UUID(uuidString: session.id),
                  TimerAlarmNotifications.wasAlarmKitScheduled(sessionID: session.id),
                  !alarms.contains(where: { $0.id == alarmID }),
                  activeSessionID == session.id,
                  isAlertPlaying else {
                return
            }
            stopAlert(cancelScheduledAlarm: false)
        } catch {
            playbackError =
                "The running timer could not be checked after an alarm update: " +
                    error.localizedDescription
        }
    }

    func previewAlarm(style: TimerAlarmStyle) {
        hapticWorkItems.forEach { $0.cancel() }
        hapticWorkItems.removeAll()
        repeatingHapticTask?.cancel()
        repeatingHapticTask = nil
        player?.stop()
        player = nil

        if style.usesVibration {
            scheduleHaptics(
                ringCount: 2,
                interval: style.hapticInterval,
                style: style
            )
        } else if let soundFileName = style.soundFileName {
            playAlarmSound(fileName: soundFileName, playCount: 2)
        }
    }

    func triggerCompletionAlert(sessionID: String, style: TimerAlarmStyle) {
        guard UserDefaults.standard.string(forKey: Self.completionAlertSessionIDKey) != sessionID,
              (activeSessionID != sessionID || !isAlertPlaying) else {
            return
        }
        if TimerAlarmNotifications.wasAlarmKitScheduled(sessionID: sessionID) {
            UserDefaults.standard.set(sessionID, forKey: Self.completionAlertSessionIDKey)
            return
        }
        if let message = TimerAlarmNotifications.cancel(sessionID: sessionID) {
            playbackError = message
            return
        }
        UserDefaults.standard.set(sessionID, forKey: Self.completionAlertSessionIDKey)
        beginForegroundAlert(
            notificationID: "foreground-\(sessionID)",
            sessionID: sessionID,
            alarmStyle: style
        )
    }

    func prepareForBackgroundDelivery(
        session: TrackedSession,
        style: TimerAlarmStyle
    ) {
        do {
            if try TimerAlarmNotifications.hasAlarmKitAlarm(sessionID: session.id) {
                return
            }
        } catch {
            playbackError =
                "The scheduled iPhone alarm could not be checked: \(error.localizedDescription)"
            return
        }
        if TimerAlarmNotifications.wasAlarmKitScheduled(sessionID: session.id) {
            stopAlert(cancelScheduledAlarm: false)
            return
        }
        guard activeSessionID == session.id, isAlertPlaying else { return }
        if !style.usesVibration,
           let estimate = session.estimatedDurationSeconds,
           session.elapsed(at: Date()) >= TimeInterval(estimate) {
            return
        }
        Task { [weak self] in
            let result = await TimerAlarmNotifications.scheduleBackgroundHandoff(
                for: session,
                style: style
            )
            guard let self, self.activeSessionID == session.id else { return }
            if let message = result.failureMessage {
                self.playbackError = message
            }
        }
    }

    private func beginForegroundAlert(
        notificationID: String,
        sessionID: String?,
        alarmStyle: TimerAlarmStyle
    ) {
        if activeSessionID == sessionID,
           isAlertPlaying,
           player != nil || !hapticWorkItems.isEmpty {
            return
        }
        activeNotificationID = notificationID
        activeSessionID = sessionID
        isAlertPlaying = true
        playbackError = nil

        if alarmStyle.usesVibration {
            startRepeatingHaptics(
                interval: alarmStyle.hapticInterval,
                style: alarmStyle
            )
        } else if let soundFileName = alarmStyle.soundFileName {
            playAlarmSound(fileName: soundFileName, playCount: nil)
        }
    }

    private func playAlarmSound(fileName: String, playCount: Int?) {
        do {
            let resourceName = (fileName as NSString).deletingPathExtension
            let fileExtension = (fileName as NSString).pathExtension
            guard let soundURL = Bundle.main.url(
                forResource: resourceName,
                withExtension: fileExtension
            ) else {
                throw TimerAlarmPlaybackError.soundFileMissing(fileName)
            }
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .default, options: [.duckOthers])
            try audioSession.setActive(true)
            audioSessionIsActive = true
            let alarmPlayer = try AVAudioPlayer(contentsOf: soundURL)
            alarmPlayer.delegate = self
            alarmPlayer.numberOfLoops = playCount.map { max(0, $0 - 1) } ?? -1
            guard alarmPlayer.prepareToPlay(), alarmPlayer.play() else {
                throw TimerAlarmPlaybackError.couldNotStart
            }
            player = alarmPlayer
        } catch {
            let playbackMessage = "The timer alarm sound could not play: \(error.localizedDescription)"
            playbackError = playbackMessage
            if audioSessionIsActive {
                do {
                    try AVAudioSession.sharedInstance().setActive(
                        false,
                        options: .notifyOthersOnDeactivation
                    )
                    audioSessionIsActive = false
                } catch {
                    playbackError = "\(playbackMessage) The audio session could not be closed: \(error.localizedDescription)"
                }
            }
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(
        _ finishedPlayer: AVAudioPlayer,
        successfully flag: Bool
    ) {
        let finishedPlayerID = ObjectIdentifier(finishedPlayer)
        Task { @MainActor [weak self] in
            guard let self,
                  self.player.map({ ObjectIdentifier($0) }) == finishedPlayerID else {
                return
            }
            if !flag {
                self.playbackError = "The timer alarm sound did not finish playing successfully."
            }
            self.stopAlert(cancelScheduledAlarm: false)
        }
    }

    private func scheduleHaptics(
        ringCount: Int,
        interval: TimeInterval,
        style: TimerAlarmStyle
    ) {
        let generator = UIImpactFeedbackGenerator(
            style: style == .vibrationTwo ? .heavy : .medium
        )
        generator.prepare()
        for ring in 0..<ringCount {
            let workItem = DispatchWorkItem {
                if style == .vibrationTwo {
                    generator.impactOccurred(intensity: 1)
                } else {
                    generator.impactOccurred()
                }
            }
            hapticWorkItems.append(workItem)
            DispatchQueue.main.asyncAfter(
                deadline: .now() + Double(ring) * interval,
                execute: workItem
            )
        }
    }

    private func startRepeatingHaptics(
        interval: TimeInterval,
        style: TimerAlarmStyle
    ) {
        let generator = UIImpactFeedbackGenerator(
            style: style == .vibrationTwo ? .heavy : .medium
        )
        generator.prepare()
        if style == .vibrationTwo {
            generator.impactOccurred(intensity: 1)
        } else {
            generator.impactOccurred()
        }
        repeatingHapticTask = Task { [weak self] in
            while !Task.isCancelled {
                if style == .vibrationTwo {
                    generator.impactOccurred(intensity: 1)
                } else {
                    generator.impactOccurred()
                }
                do {
                    try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                } catch {
                    return
                }
                guard self?.isAlertPlaying == true else { return }
            }
        }
    }
}

private enum TimerAlarmPlaybackError: LocalizedError {
    case soundFileMissing(String)
    case couldNotStart

    var errorDescription: String? {
        switch self {
        case .soundFileMissing(let fileName):
            return "The alarm sound file \(fileName) is missing from the app."
        case .couldNotStart:
            return "The alarm audio player could not start."
        }
    }
}
