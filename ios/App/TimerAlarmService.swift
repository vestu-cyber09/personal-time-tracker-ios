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
    private var player: AVAudioPlayer?
    private var audioSessionIsActive = false
    private var activeNotificationID: String?
    private var activeSessionID: String?
    private var hapticWorkItems: [DispatchWorkItem] = []

    private init() {}

    func configure() {
        notificationCenter.delegate = nil
    }

    func stopAlert(cancelScheduledAlarm: Bool = true) {
        hapticWorkItems.forEach { $0.cancel() }
        hapticWorkItems.removeAll()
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

    func previewAlarm(style: TimerAlarmStyle) {
        hapticWorkItems.forEach { $0.cancel() }
        hapticWorkItems.removeAll()
        player?.stop()
        player = nil

        if style == .vibration {
            scheduleHaptics()
        } else if let soundFileName = style.soundFileName {
            playAlarmSound(fileName: soundFileName, loops: 0)
        }
    }

    func triggerCompletionAlert(sessionID: String, style: TimerAlarmStyle) {
        do {
            if try TimerAlarmNotifications.hasAlarmKitAlarm(sessionID: sessionID) {
                return
            }
        } catch {
            playbackError =
                "The scheduled iPhone alarm could not be checked: \(error.localizedDescription)"
            return
        }
        guard activeSessionID != sessionID || !isAlertPlaying else {
            return
        }
        beginForegroundAlert(
            notificationID: "foreground-\(sessionID)",
            sessionID: sessionID,
            alarmStyle: style,
            loops: 2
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
        guard activeSessionID == session.id, isAlertPlaying else { return }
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
        alarmStyle: TimerAlarmStyle,
        loops: Int = 0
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

        if alarmStyle == .vibration {
            scheduleHaptics()
        } else if let soundFileName = alarmStyle.soundFileName {
            playAlarmSound(fileName: soundFileName, loops: loops)
        }
    }

    private func playAlarmSound(fileName: String, loops: Int) {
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
            alarmPlayer.numberOfLoops = loops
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
