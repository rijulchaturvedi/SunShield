import SwiftUI
import WatchKit

@main
struct SunShieldWatchApp: App {

    @StateObject private var doseEngine = UVDoseEngine()
    @StateObject private var dataStore = DataStore.shared

    var body: some Scene {
        WindowGroup {
            if dataStore.isOnboarded {
                WatchDashboardView()
                    .environmentObject(doseEngine)
                    .environmentObject(dataStore)
                    .onAppear {
                        doseEngine.updateProfile(dataStore.profile)
                        doseEngine.startAutomatic()
                    }
            } else {
                WatchOnboardingView()
                    .environmentObject(dataStore)
            }
        }
    }
}
