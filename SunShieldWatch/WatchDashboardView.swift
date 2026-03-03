import SwiftUI
import WatchKit

/// Main Watch dashboard. Runs fully automatically.
/// Shows UV status, dose ring, and auto-detected outdoor status.
/// Manual override is available but tucked away, not the primary interaction.
struct WatchDashboardView: View {

    @EnvironmentObject var engine: UVDoseEngine
    @EnvironmentObject var dataStore: DataStore
    @State private var showingAlert = false
    @State private var activeAlert: SunAlert?

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                // MARK: - Dose Ring
                DoseRingView(
                    percentage: engine.dosePercentage,
                    uvIndex: engine.currentUVIndex,
                    riskLevel: engine.riskLevel
                )
                .frame(height: 120)

                // MARK: - Auto Status
                statusSection

                // MARK: - Detection Info
                detectionBadge

                // MARK: - Time Warning
                if engine.isOutdoors, let minutes = engine.minutesToWarning {
                    HStack {
                        Image(systemName: "timer")
                            .foregroundColor(.yellow)
                        Text(timeWarningText(minutes: minutes))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 4)
                }

                // MARK: - SPF Button (only manual action needed)
                Button {
                    logSunscreen()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "drop.fill")
                            .font(.caption)
                        Text(spfButtonText)
                            .font(.system(.caption2))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.cyan)
                .padding(.top, 4)

                // MARK: - Override (collapsed, only if needed)
                overrideSection
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("SunShield")
        .onChange(of: engine.currentAlert()) { alert in
            if let alert = alert {
                activeAlert = alert
                showingAlert = true
                triggerHaptic(for: alert)
            }
        }
        .alert(activeAlert?.title ?? "", isPresented: $showingAlert) {
            Button("OK") { showingAlert = false }
        } message: {
            Text(activeAlert?.message ?? "")
        }
    }

    // MARK: - Status Section

    private var statusSection: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Circle()
                    .fill(riskColor)
                    .frame(width: 8, height: 8)
                Text("UV \(engine.riskLevel.rawValue)")
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.semibold)
            }

            Text(String(format: "%.1f SED today", engine.cumulativeSED))
                .font(.system(.caption2, design: .rounded))
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Auto-Detection Badge

    private var detectionBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: engine.isOutdoors ? "sun.max.fill" : "house.fill")
                .font(.system(size: 10))
                .foregroundColor(engine.isOutdoors ? .orange : .blue)

            Text(detectionText)
                .font(.system(size: 10, design: .rounded))
                .foregroundColor(.secondary)

            if engine.isAutoTracking {
                Text("AUTO")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .foregroundColor(.green)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.green.opacity(0.2)))
            }
        }
    }

    private var detectionText: String {
        if !engine.isAutoTracking {
            return engine.isOutdoors ? "Outside (manual)" : "Inside (manual)"
        }
        let activity = engine.activityStatus
        if engine.isOutdoors {
            return activity == "Unknown" ? "Outside" : "Outside · \(activity)"
        } else {
            return "Inside"
        }
    }

    // MARK: - Override Section

    private var overrideSection: some View {
        Group {
            if !engine.isAutoTracking {
                Button {
                    engine.clearOverride()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption2)
                        Text("Back to auto")
                            .font(.system(.caption2))
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .padding(.top, 2)
            } else {
                // Small override button, not prominent
                Button {
                    engine.manualOverride(isOutdoors: !engine.isOutdoors)
                } label: {
                    Text(engine.isOutdoors ? "Not outside? Tap here" : "Actually outside? Tap here")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
    }

    // MARK: - SPF Button Text

    private var spfButtonText: String {
        if let appliedAt = dataStore.profile.sunscreenAppliedAt {
            let elapsed = Date().timeIntervalSince(appliedAt)
            if elapsed < 7200 {
                let remaining = Int((7200 - elapsed) / 60)
                return "SPF active · \(remaining)m left"
            } else {
                return "Reapply sunscreen!"
            }
        }
        return "Log sunscreen"
    }

    // MARK: - Helpers

    private var riskColor: Color {
        switch engine.riskLevel {
        case .low:      return .green
        case .moderate: return .yellow
        case .high:     return .orange
        case .veryHigh: return .red
        case .extreme:  return .purple
        }
    }

    private func timeWarningText(minutes: Int) -> String {
        if minutes > 480 {
            return "Safe for today"
        } else if minutes > 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "\(hours)h \(mins)m to limit"
        } else {
            return "\(minutes) min to limit"
        }
    }

    private func logSunscreen() {
        var profile = dataStore.profile
        profile.currentSPF = 50
        profile.sunscreenAppliedAt = Date()
        dataStore.profile = profile
        engine.updateProfile(profile)

        WKInterfaceDevice.current().play(.success)
    }

    private func triggerHaptic(for alert: SunAlert) {
        switch alert {
        case .warning:
            WKInterfaceDevice.current().play(.notification)
        case .danger:
            WKInterfaceDevice.current().play(.directionUp)
        case .reapplySunscreen:
            WKInterfaceDevice.current().play(.click)
        }
    }
}
