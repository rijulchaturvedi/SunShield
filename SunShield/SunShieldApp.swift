import SwiftUI

@main
struct SunShieldApp: App {

    @StateObject private var dataStore = DataStore.shared
    @StateObject private var doseEngine = UVDoseEngine()

    var body: some Scene {
        WindowGroup {
            if dataStore.isOnboarded {
                MainTabView()
                    .environmentObject(dataStore)
                    .environmentObject(doseEngine)
                    .onAppear {
                        doseEngine.updateProfile(dataStore.profile)
                        doseEngine.startAutomatic()
                    }
            } else {
                OnboardingView()
                    .environmentObject(dataStore)
            }
        }
    }
}
