import SwiftUI

/// Main iPhone tab view with Dashboard, History, and Settings tabs.
struct MainTabView: View {

    @EnvironmentObject var doseEngine: UVDoseEngine
    @EnvironmentObject var dataStore: DataStore

    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "sun.max.fill")
                }

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "chart.bar.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
        .tint(.orange)
    }
}

// MARK: - Dashboard View

struct DashboardView: View {

    @EnvironmentObject var engine: UVDoseEngine
    @EnvironmentObject var dataStore: DataStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // UV Index Card
                    uvIndexCard

                    // Dose Progress
                    doseCard

                    // Hourly Forecast
                    if !engine.hourlyForecast.isEmpty {
                        forecastCard
                    }

                    // Quick Actions
                    actionRow
                }
                .padding()
            }
            .navigationTitle("SunShield")
            .refreshable {
                await engine.fetchUVData()
            }
        }
    }

    private var uvIndexCard: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "sun.max.fill")
                    .foregroundColor(.orange)
                Text("Current UV Index")
                    .font(.headline)
                Spacer()
                if let time = engine.lastUpdated {
                    Text(time, style: .time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text(String(format: "%.0f", engine.currentUVIndex))
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundColor(riskColor)

                VStack(alignment: .leading) {
                    Text(engine.riskLevel.rawValue)
                        .font(.title3.bold())
                        .foregroundColor(riskColor)
                    Text(riskAdvice)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
    }

    private var doseCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Daily UV Dose")
                    .font(.headline)
                Spacer()
                Text(String(format: "%.1f / %.1f SED",
                             engine.cumulativeSED,
                             dataStore.profile.skinType.dangerThresholdSED))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.gray.opacity(0.2))

                    RoundedRectangle(cornerRadius: 8)
                        .fill(
                            LinearGradient(
                                colors: [.green, .yellow, .orange, .red],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * min(engine.dosePercentage, 1.0))
                        .animation(.easeInOut, value: engine.dosePercentage)
                }
            }
            .frame(height: 16)

            if engine.isOutdoors, let minutes = engine.minutesToWarning {
                HStack {
                    Image(systemName: "timer")
                        .foregroundColor(.yellow)
                    Text(minutesToLimitText(minutes))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
    }

    private var forecastCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hourly UV Forecast")
                .font(.headline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(engine.hourlyForecast) { hour in
                        VStack(spacing: 4) {
                            Text(String(format: "%.0f", hour.uvIndex))
                                .font(.system(.body, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(forecastColor(for: hour.uvIndex))

                            RoundedRectangle(cornerRadius: 4)
                                .fill(forecastColor(for: hour.uvIndex))
                                .frame(width: 24, height: max(4, hour.uvIndex * 6))

                            Text(hour.hour, format: .dateTime.hour())
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
    }

    private var actionRow: some View {
        VStack(spacing: 12) {
            // Auto-detection status
            HStack(spacing: 8) {
                Image(systemName: engine.isOutdoors ? "sun.max.fill" : "house.fill")
                    .foregroundColor(engine.isOutdoors ? .orange : .blue)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(engine.isOutdoors ? "Outdoors" : "Indoors")
                            .font(.headline)
                        if engine.isAutoTracking {
                            Text("AUTO")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.green.opacity(0.15)))
                        }
                    }
                    Text(engine.isOutdoors
                         ? "Detected: \(engine.activityStatus) · Tracking UV dose"
                         : "Not accumulating UV dose")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))

            HStack(spacing: 12) {
                // SPF button (the only manual action)
                Button {
                    var profile = dataStore.profile
                    profile.currentSPF = 50
                    profile.sunscreenAppliedAt = Date()
                    dataStore.profile = profile
                    engine.updateProfile(profile)
                } label: {
                    Label("Log Sunscreen", systemImage: "drop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.cyan)

                // Override button (secondary)
                Button {
                    if engine.isAutoTracking {
                        engine.manualOverride(isOutdoors: !engine.isOutdoors)
                    } else {
                        engine.clearOverride()
                    }
                } label: {
                    Label(
                        engine.isAutoTracking ? "Override" : "Auto",
                        systemImage: engine.isAutoTracking ? "hand.tap" : "arrow.counterclockwise"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.secondary)
            }
        }
    }

    private var riskColor: Color {
        switch engine.riskLevel {
        case .low:      return .green
        case .moderate: return .yellow
        case .high:     return .orange
        case .veryHigh: return .red
        case .extreme:  return .purple
        }
    }

    private var riskAdvice: String {
        switch engine.riskLevel {
        case .low:      return "No protection needed"
        case .moderate: return "Wear sunglasses"
        case .high:     return "Apply sunscreen, wear a hat"
        case .veryHigh: return "Avoid midday sun, use SPF 50+"
        case .extreme:  return "Stay indoors if possible"
        }
    }

    private func minutesToLimitText(_ minutes: Int) -> String {
        if minutes > 480 {
            return "You're safe for the rest of the day"
        } else if minutes > 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "~\(hours)h \(mins)m until warning threshold"
        } else {
            return "~\(minutes) minutes until warning threshold"
        }
    }

    private func forecastColor(for uvi: Double) -> Color {
        switch uvi {
        case 0..<3:  return .green
        case 3..<6:  return .yellow
        case 6..<8:  return .orange
        case 8..<11: return .red
        default:     return .purple
        }
    }
}
