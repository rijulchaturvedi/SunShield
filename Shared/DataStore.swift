import Foundation

/// Persists skin profile and daily exposure history using UserDefaults.
/// Shared between the iOS companion app and the Watch app via App Groups.
class DataStore: ObservableObject {

    static let shared = DataStore()

    private let defaults: UserDefaults
    private let profileKey = "sunshield_skin_profile"
    private let exposureKey = "sunshield_daily_exposure"
    private let onboardedKey = "sunshield_onboarded"

    @Published var profile: SkinProfile {
        didSet { saveProfile() }
    }

    @Published var isOnboarded: Bool {
        didSet { defaults.set(isOnboarded, forKey: onboardedKey) }
    }

    /// Daily exposure log: [ISO date string : cumulative SED]
    @Published var dailyExposure: [String: Double] = [:]

    init() {
        // Use App Group for shared data between iOS and watchOS.
        // In production, replace with your actual App Group identifier.
        if let groupDefaults = UserDefaults(suiteName: "group.com.sunshield.app") {
            self.defaults = groupDefaults
        } else {
            self.defaults = .standard
        }

        self.isOnboarded = defaults.bool(forKey: onboardedKey)

        if let data = defaults.data(forKey: profileKey),
           let decoded = try? JSONDecoder().decode(SkinProfile.self, from: data) {
            self.profile = decoded
        } else {
            self.profile = .default
        }

        loadExposure()
    }

    // MARK: - Profile

    private func saveProfile() {
        if let encoded = try? JSONEncoder().encode(profile) {
            defaults.set(encoded, forKey: profileKey)
        }
    }

    // MARK: - Exposure Logging

    func recordExposure(_ sed: Double, for date: Date = Date()) {
        let key = dateKey(for: date)
        dailyExposure[key, default: 0] += sed
        saveExposure()
    }

    func exposureForToday() -> Double {
        dailyExposure[dateKey(for: Date())] ?? 0
    }

    func exposureHistory(days: Int = 7) -> [(date: String, sed: Double)] {
        let calendar = Calendar.current
        return (0..<days).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else {
                return nil
            }
            let key = dateKey(for: date)
            return (date: key, sed: dailyExposure[key] ?? 0)
        }.reversed()
    }

    private func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func saveExposure() {
        if let encoded = try? JSONEncoder().encode(dailyExposure) {
            defaults.set(encoded, forKey: exposureKey)
        }
    }

    private func loadExposure() {
        if let data = defaults.data(forKey: exposureKey),
           let decoded = try? JSONDecoder().decode([String: Double].self, from: data) {
            dailyExposure = decoded
        }
    }
}
