import Foundation
import CoreLocation
import CoreMotion

/// Manages location access and automatic indoor/outdoor detection.
///
/// Uses three signals to determine if the user is outdoors:
/// 1. GPS accuracy (< 65m = likely outdoors, GPS has line of sight)
/// 2. CoreMotion activity (walking/running/cycling = likely outdoors)
/// 3. Time of day (nighttime = assume indoors regardless)
///
/// The app runs in the background using significant location changes
/// so it can track transitions without draining battery.
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {

    @Published var lastLocation: CLLocation?
    @Published var isLikelyOutdoors: Bool = false
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var currentActivity: ActivityType = .unknown
    @Published var outdoorConfidence: Double = 0.0 // 0.0 to 1.0

    private let locationManager = CLLocationManager()
    private let motionActivityManager = CMMotionActivityManager()
    private let pedometer = CMPedometer()

    // Signals used to compute outdoor probability
    private var gpsSignal: Bool = false
    private var motionSignal: Bool = false
    private var isDaytime: Bool = true

    enum ActivityType: String {
        case stationary = "Stationary"
        case walking = "Walking"
        case running = "Running"
        case cycling = "Cycling"
        case driving = "Driving"
        case unknown = "Unknown"
    }

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest

        // Background location is only enabled on iOS if the app
        // has declared the "location" UIBackgroundMode in Info.plist.
        // On watchOS these APIs don't exist. On iOS we skip them
        // to avoid crashes if the entitlement isn't set yet.
        // The Watch is the primary passive tracker anyway.
    }

    // MARK: - Start Everything

    /// Call once at app launch. Requests permissions and begins all monitoring.
    func startAutoDetection() {
        requestAuthorization()
        startMotionTracking()
        updateDaytimeStatus()

        // Refresh daytime status every 30 minutes
        Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            self?.updateDaytimeStatus()
        }
    }

    func requestAuthorization() {
        locationManager.requestAlwaysAuthorization()
    }

    func requestLocation() {
        locationManager.requestLocation()
    }

    // MARK: - Location Tracking

    func startContinuousUpdates() {
        locationManager.startUpdatingLocation()
    }

    func stopContinuousUpdates() {
        locationManager.stopUpdatingLocation()
    }

    /// Low-power background monitoring. Fires only on significant movement (~500m).
    /// Only available on iOS, not watchOS.
    func startSignificantLocationMonitoring() {
        #if os(iOS)
        if CLLocationManager.significantLocationChangeMonitoringAvailable() {
            locationManager.startMonitoringSignificantLocationChanges()
        }
        #endif
    }

    // MARK: - Motion Activity Tracking

    private func startMotionTracking() {
        guard CMMotionActivityManager.isActivityAvailable() else {
            print("Motion activity not available on this device")
            return
        }

        motionActivityManager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity = activity, let self = self else { return }

            if activity.walking {
                self.currentActivity = .walking
                self.motionSignal = true
            } else if activity.running {
                self.currentActivity = .running
                self.motionSignal = true
            } else if activity.cycling {
                self.currentActivity = .cycling
                self.motionSignal = true
            } else if activity.automotive {
                self.currentActivity = .driving
                self.motionSignal = false // In a car, not exposed to sun
            } else if activity.stationary {
                self.currentActivity = .stationary
                self.motionSignal = false
            } else {
                self.currentActivity = .unknown
                // Keep previous motion signal on unknown
            }

            self.recalculateOutdoorStatus()
        }
    }

    // MARK: - Daytime Check

    private func updateDaytimeStatus() {
        let hour = Calendar.current.component(.hour, from: Date())
        // Roughly: sun is up between 6 AM and 8 PM (conservative)
        // In production you'd use actual sunrise/sunset for the location
        isDaytime = hour >= 6 && hour <= 20
        recalculateOutdoorStatus()
    }

    // MARK: - Outdoor Probability

    /// Combines all signals into a single outdoor confidence score.
    private func recalculateOutdoorStatus() {
        // If it's nighttime, UV is essentially zero, so no tracking needed
        guard isDaytime else {
            outdoorConfidence = 0.0
            isLikelyOutdoors = false
            return
        }

        var confidence = 0.0

        // GPS accuracy is the strongest signal (weight: 0.5)
        if gpsSignal {
            confidence += 0.5
        }

        // Active movement is a strong outdoor indicator (weight: 0.35)
        if motionSignal {
            confidence += 0.35
        }

        // Daytime baseline (weight: 0.15)
        // If we're getting location updates at all and it's daytime,
        // there's a small baseline probability
        confidence += 0.15

        outdoorConfidence = min(confidence, 1.0)

        // Threshold: 50% confidence = outdoors
        isLikelyOutdoors = outdoorConfidence >= 0.5
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        lastLocation = location

        // GPS accuracy < 65m strongly suggests outdoors (GPS has sky visibility)
        // > 100m suggests indoors (WiFi/cell only)
        // 65-100m is ambiguous
        let accuracy = location.horizontalAccuracy
        if accuracy < 65 {
            gpsSignal = true
        } else if accuracy > 100 {
            gpsSignal = false
        }
        // Between 65-100m, keep previous state to avoid flickering

        recalculateOutdoorStatus()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus

        switch manager.authorizationStatus {
        case .authorizedAlways:
            // Best case: we can track in background
            startContinuousUpdates()
            startSignificantLocationMonitoring()
        case .authorizedWhenInUse:
            // Can only track while app is visible
            startContinuousUpdates()
        default:
            break
        }
    }

    // MARK: - Manual Override

    /// User can manually override outdoor status if auto-detection is wrong.
    /// Override expires after 1 hour.
    @Published var manualOverride: Bool? = nil
    private var overrideTimer: Timer?

    func setManualOverride(isOutdoors: Bool) {
        manualOverride = isOutdoors
        isLikelyOutdoors = isOutdoors

        // Clear override after 1 hour
        overrideTimer?.invalidate()
        overrideTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: false) { [weak self] _ in
            self?.manualOverride = nil
            self?.recalculateOutdoorStatus()
        }
    }

    func clearManualOverride() {
        manualOverride = nil
        overrideTimer?.invalidate()
        recalculateOutdoorStatus()
    }
}
