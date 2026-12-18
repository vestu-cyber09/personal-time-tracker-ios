import GoogleSignIn
import SwiftUI
import UIKit

@main
struct PersonalTimeTrackerApp: App {
    init() {
        configureListSurfaces()
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: GoogleOAuthConfiguration.iosClientID,
            serverClientID: GoogleOAuthConfiguration.webClientID
        )
        TimerAlarmService.shared.configure()
    }

    private func configureListSurfaces() {
        UITableView.appearance().backgroundColor = .black
        UITableViewCell.appearance().backgroundColor = .black
        UICollectionView.appearance().backgroundColor = .black
        UICollectionViewCell.appearance().backgroundColor = .black
    }

    var body: some Scene {
        WindowGroup {
            TimerView()
        }
    }
}
