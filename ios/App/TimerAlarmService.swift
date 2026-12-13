import AVFoundation
import Combine
import Foundation
import UIKit
import UserNotifications

@MainActor
final class TimerAlarmService: ObservableObject {
    static let shared = TimerAlarmService()

    @Published private(set) var isAlertPlaying = false
    @Published private(set) var playbackError: String?

    private let notificationCenter = UNUserNotificationCenter.current()
    private let notificationDelegate = TimerAlarmNotificationDelegate()
    private var player: AVAudioPlayer?
    private var audioSessionIsActive = false
    private var activeNotificationID: String?
    private var activeSessionID: String?
    private var hapticWorkItems: [DispatchWorkItem] = []

    private init() {}

    func configure() {
        let stopAction = UNNotificationAction(
            identifier: TimerAlarmNotifications.stopActionIdentifier,
            title: "Stop",
            options: []
        )
        notificationCenter.setNotificationCategories([
            UNNotificationCategory(
                identifier: TimerAlarmNotifications.categoryIdentifier,
                actions: [stopAction],
                intentIdentifiers: [],
                options: []
            )
        ])
        notificationDelegate.onForegroundAlarm = { [weak self] notificationID, sessionID, alarmStyle in
            self?.beginForegroundAlert(
                notificationID: notificationID,
                sessionID: sessionID,
                alarmStyle: alarmStyle
            )
        }
        notificationDelegate.onStopAlarm = { [weak self] sessionID, notificationID in
            self?.activeSessionID = sessionID
            self?.activeNotificationID = notificationID
            self?.stopAlert()
        }
        notificationCenter.delegate = notificationDelegate
    }

    func refreshDeliveredAlarmState() {
        notificationCenter.getDeliveredNotifications { [weak self] notifications in
            guard let notification = notifications.first(where: {
                $0.request.content.categoryIdentifier == TimerAlarmNotifications.categoryIdentifier
            }) else {
                Task { @MainActor in
                    if self?.isAlertPlaying == true {
                        self?.stopAlert()
                    }
                }
                return
            }
            Task { @MainActor in
                guard let self else { return }
                self.activeNotificationID = notification.request.identifier
                self.activeSessionID = notification.request.content.userInfo["sessionID"] as? String
                self.isAlertPlaying = true
                let alarmStyle = (notification.request.content.userInfo["alarmStyle"] as? String)
                    .flatMap(TimerAlarmStyle.init(rawValue:)) ?? .soft
                if alarmStyle == .vibration {
                    self.scheduleHaptics()
                }
            }
        }
    }

    func stopAlert() {
        hapticWorkItems.forEach { $0.cancel() }
        hapticWorkItems.removeAll()
        player?.stop()
        player = nil
        if let activeNotificationID {
            notificationCenter.removeDeliveredNotifications(withIdentifiers: [activeNotificationID])
            notificationCenter.removePendingNotificationRequests(withIdentifiers: [activeNotificationID])
        }
        if let activeSessionID {
            TimerAlarmNotifications.cancel(sessionID: activeSessionID)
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

    func previewAlarm(style: TimerAlarmStyle) {
        hapticWorkItems.forEach { $0.cancel() }
        hapticWorkItems.removeAll()
        player?.stop()
        player = nil

        if style == .vibration {
            scheduleHaptics()
        } else if let soundFileName = style.soundFileName {
            playAlarmSound(fileName: soundFileName)
        }
    }

    private func beginForegroundAlert(
        notificationID: String,
        sessionID: String?,
        alarmStyle: TimerAlarmStyle
    ) {
        activeNotificationID = notificationID
        activeSessionID = sessionID
        isAlertPlaying = true
        playbackError = nil

        if alarmStyle == .vibration {
            scheduleHaptics()
        } else if let soundFileName = alarmStyle.soundFileName {
            playAlarmSound(fileName: soundFileName)
        }
    }

    private func playAlarmSound(fileName: String) {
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

    private func scheduleHaptics() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        for ring in 0..<5 {
            let workItem = DispatchWorkItem {
                generator.impactOccurred()
            }
            hapticWorkItems.append(workItem)
            DispatchQueue.main.asyncAfter(
                deadline: .now() + Double(ring) * 1.5,
                execute: workItem
            )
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

private final class TimerAlarmNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    var onForegroundAlarm: (@MainActor (String, String?, TimerAlarmStyle) -> Void)?
    var onStopAlarm: (@MainActor (String?, String) -> Void)?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        guard notification.request.content.categoryIdentifier ==
                TimerAlarmNotifications.categoryIdentifier else {
            completionHandler([.banner, .list, .sound])
            return
        }
        let notificationID = notification.request.identifier
        let sessionID = notification.request.content.userInfo["sessionID"] as? String
        let alarmStyle = (notification.request.content.userInfo["alarmStyle"] as? String)
            .flatMap(TimerAlarmStyle.init(rawValue:)) ?? .soft
        Task { @MainActor [weak self] in
            self?.onForegroundAlarm?(notificationID, sessionID, alarmStyle)
        }
        completionHandler([.banner, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        guard response.actionIdentifier == TimerAlarmNotifications.stopActionIdentifier else {
            completionHandler()
            return
        }
        let sessionID = response.notification.request.content.userInfo["sessionID"] as? String
        let notificationID = response.notification.request.identifier
        Task { @MainActor [weak self] in
            self?.onStopAlarm?(sessionID, notificationID)
            completionHandler()
        }
    }
}
