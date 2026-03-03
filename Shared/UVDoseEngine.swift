import Foundation
import CoreLocation
import Combine

/// Core UV dose calculation engine.
/// Tracks cumulative Standard Erythemal Dose (SED) throughout the day.
///
/// FULLY AUTOMATIC: Listens to LocationManager's outdoor detection
/// and accumulates dose without any user interaction.
///
/// Uses Open-Meteo free API for UV data (no API key required).
@MainActor
class UVDoseEngine: ObservableObject {

    // MARK: - Published State

    @Published var currentUVIndex: Double = 0.0
    @Published var cumulativeSED: Double = 0.0
    @Published var isOutdoors: Bool = false
    @Published var outdoorConfidence: Double = 0.0
    @Published var activityStatus: String = "Unknown"
    @Published var riskLevel: RiskLevel = .low
    @Published var minutesToWarning: Int?
    @Published var hourlyForecast: [HourlyUV] = []
    @Published var lastUpdated: Date?
    @Published var fetchError: String?
    @Published var isAutoTracking: Bool = true

    // MARK: - Dependencies

    let locationManager = LocationManager()
    private var profile: SkinProfile
    private var trackingTimer: Timer?
    private var uvRefreshTimer: Timer?
    private var lastTickDate: Date?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Types

    enum RiskLevel: String, Comparable {
        case low = "Low"
        case moderate = "Moderate"
        case high = "High"
        case veryHigh = "Very High"
        case extreme = "Extreme"

        var color: String {
            switch self {
            case .low:      return "green"
            case .moderate: return "yellow"
            case .high:     return "orange"
            case .veryHigh: return "red"
            case .extreme:  return "purple"
            }
        }

        static func < (lhs: RiskLevel, rhs: RiskLevel) -> Bool {
            let order: [RiskLevel] = [.low, .moderate, .high, .veryHigh, .extreme]
            return (order.firstIndex(of: lhs) ?? 0) < (order.firstIndex(of: rhs) ?? 0)
        }
    }

    struct HourlyUV: Identifiable {
        let id = UUID()
        let hour: Date
        let uvIndex: Double
    }

    // MARK: - Init

    init(profile: SkinProfile = .default) {
        self.profile = profile
    }

    // MARK: - Profile Updates

    func updateProfile(_ newProfile: SkinProfile) {
        self.profile = newProfile
        recalculateRisk()
    }

    // MARK: - Automatic Lifecycle

    /// Call once at app launch. Sets up everything to run automatically.
    func startAutomatic() {
        // Start location + motion detection
        locationManager.startAutoDetection()

        // Listen to outdoor status changes from LocationManager
        locationManager.$isLikelyOutdoors
            .receive(on: RunLoop.main)
            .sink { [weak self] outdoors in
                self?.isOutdoors = outdoors
            }
            .store(in: &cancellables)

        locationManager.$outdoorConfidence
            .receive(on: RunLoop.main)
            .sink { [weak self] confidence in
                self?.outdoorConfidence = confidence
            }
            .store(in: &cancellables)

        locationManager.$currentActivity
            .receive(on: RunLoop.main)
            .sink { [weak self] activity in
                self?.activityStatus = activity.rawValue
            }
            .store(in: &cancellables)

        // Start dose accumulation timer (ticks every 60s)
        startTracking()

        // Fetch UV data now, then refresh every 15 minutes
        Task { await fetchUVData() }
        uvRefreshTimer = Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.fetchUVData()
            }
        }

        // Reset daily dose at midnight
        scheduleMidnightReset()
    }

    func stopAutomatic() {
        stopTracking()
        uvRefreshTimer?.invalidate()
        uvRefreshTimer = nil
        locationManager.stopContinuousUpdates()
        cancellables.removeAll()
    }

    // MARK: - Manual Override

    /// User can override auto-detection if it's wrong.
    func manualOverride(isOutdoors: Bool) {
        locationManager.setManualOverride(isOutdoors: isOutdoors)
        isAutoTracking = false

        // Re-enable auto after 1 hour (matches LocationManager's override timer)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3600) { [weak self] in
            self?.isAutoTracking = true
        }
    }

    func clearOverride() {
        locationManager.clearManualOverride()
        isAutoTracking = true
    }

    // MARK: - Open-Meteo API Response Models

    private struct OpenMeteoResponse: Codable {
        let current: CurrentData?
        let hourly: HourlyData?

        struct CurrentData: Codable {
            let uv_index: Double?
        }

        struct HourlyData: Codable {
            let time: [String]
            let uv_index: [Double?]
        }
    }

    // MARK: - Weather Fetching (Open-Meteo, free, no API key)

    func fetchUVData() async {
        if locationManager.lastLocation == nil {
            locationManager.requestLocation()
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }

        guard let location = locationManager.lastLocation else {
            fetchError = "Waiting for location..."
            return
        }

        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude

        let urlString = "https://api.open-meteo.com/v1/forecast?"
            + "latitude=\(lat)&longitude=\(lon)"
            + "&current=uv_index"
            + "&hourly=uv_index"
            + "&timezone=auto"
            + "&forecast_days=1"

        guard let url = URL(string: urlString) else {
            fetchError = "Invalid URL"
            return
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)

            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                fetchError = "API returned an error"
                return
            }

            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)

            if let currentUV = decoded.current?.uv_index {
                self.currentUVIndex = currentUV
                self.riskLevel = riskLevel(for: currentUV)
            }

            if let hourlyData = decoded.hourly {
                let fallbackFormatter = DateFormatter()
                fallbackFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
                fallbackFormatter.timeZone = .current

                var forecast: [HourlyUV] = []
                for (index, timeString) in hourlyData.time.enumerated() {
                    guard index < hourlyData.uv_index.count,
                          let uvValue = hourlyData.uv_index[index] else { continue }

                    if let date = fallbackFormatter.date(from: timeString) {
                        forecast.append(HourlyUV(hour: date, uvIndex: uvValue))
                    }
                }
                self.hourlyForecast = forecast
            }

            self.lastUpdated = Date()
            self.fetchError = nil
            recalculateRisk()

        } catch {
            fetchError = "Failed to fetch UV data: \(error.localizedDescription)"
            print("Open-Meteo error: \(error)")
        }
    }

    // MARK: - Continuous Tracking

    private func startTracking() {
        lastTickDate = Date()
        trackingTimer?.invalidate()
        trackingTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func stopTracking() {
        trackingTimer?.invalidate()
        trackingTimer = nil
        lastTickDate = nil
    }

    private func tick() {
        guard isOutdoors, currentUVIndex > 0 else {
            lastTickDate = Date()
            return
        }

        let now = Date()
        let elapsed = lastTickDate.map { now.timeIntervalSince($0) / 3600.0 } ?? (1.0 / 60.0)
        lastTickDate = now

        let rawSED = currentUVIndex * elapsed
        let adjustedSED = rawSED * profile.spfFactor * profile.medicationFactor
        cumulativeSED += adjustedSED

        recalculateRisk()
    }

    func resetDailyDose() {
        cumulativeSED = 0
        recalculateRisk()
    }

    private func scheduleMidnightReset() {
        let calendar = Calendar.current
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) else { return }
        let midnight = calendar.startOfDay(for: tomorrow)
        let interval = midnight.timeIntervalSince(Date())

        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
            self?.resetDailyDose()
            self?.scheduleMidnightReset() // Schedule next midnight
        }
    }

    // MARK: - Risk Calculation

    private func recalculateRisk() {
        riskLevel = riskLevel(for: currentUVIndex)

        guard currentUVIndex > 0, isOutdoors else {
            minutesToWarning = nil
            return
        }

        let remainingSED = max(0, profile.skinType.warningThresholdSED - cumulativeSED)
        let sedPerMinute = (currentUVIndex * profile.spfFactor * profile.medicationFactor) / 60.0

        if sedPerMinute > 0 {
            minutesToWarning = Int(remainingSED / sedPerMinute)
        } else {
            minutesToWarning = nil
        }
    }

    private func riskLevel(for uvi: Double) -> RiskLevel {
        switch uvi {
        case 0..<3:  return .low
        case 3..<6:  return .moderate
        case 6..<8:  return .high
        case 8..<11: return .veryHigh
        default:     return .extreme
        }
    }

    // MARK: - Alert Thresholds

    func currentAlert() -> SunAlert? {
        let effectiveMED = profile.effectiveMEDInSED
        let ratio = cumulativeSED / effectiveMED

        if ratio >= 0.85 {
            return .danger
        } else if ratio >= 0.6 {
            return .warning
        } else if profile.sunscreenNeedsReapplication {
            return .reapplySunscreen
        }
        return nil
    }

    var dosePercentage: Double {
        cumulativeSED / profile.skinType.dangerThresholdSED
    }
}

// MARK: - Alert Types

enum SunAlert: Equatable {
    case warning
    case danger
    case reapplySunscreen

    var title: String {
        switch self {
        case .warning:           return "Sun Exposure Warning"
        case .danger:            return "High Exposure. Cover Up!"
        case .reapplySunscreen:  return "Reapply Sunscreen"
        }
    }

    var message: String {
        switch self {
        case .warning:
            return "You're approaching your safe UV limit for today. Consider seeking shade or applying sunscreen."
        case .danger:
            return "You've exceeded your safe UV limit. Cover exposed skin, apply SPF 50+, or move indoors."
        case .reapplySunscreen:
            return "It's been over 2 hours since you applied sunscreen. Time to reapply!"
        }
    }

    var hapticType: String {
        switch self {
        case .warning:          return "notification"
        case .danger:           return "directionUp"
        case .reapplySunscreen: return "click"
        }
    }
}
