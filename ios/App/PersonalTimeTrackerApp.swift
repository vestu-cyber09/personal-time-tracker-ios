import GoogleSignIn
import SwiftUI

@main
struct PersonalTimeTrackerApp: App {
    init() {
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: GoogleOAuthConfiguration.iosClientID,
            serverClientID: GoogleOAuthConfiguration.webClientID
        )
    }

    var body: some Scene {
        WindowGroup {
            TimerView()
        }
    }
}
