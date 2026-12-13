import GoogleSignIn
import SwiftUI

@main
struct PersonalTimeTrackerApp: App {
    init() {
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: GoogleOAuthConfiguration.iosClientID,
            serverClientID: GoogleOAuthConfiguration.webClientID
        )
        TimerAlarmService.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            TimerView()
        }
    }
}
