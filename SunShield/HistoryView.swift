import SwiftUI

/// Shows the user's 7-day UV exposure history as a bar chart.
struct HistoryView: View {

    @EnvironmentObject var dataStore: DataStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    weeklyChart

                    statsCard
                }
                .padding()
            }
            .navigationTitle("History")
        }
    }

    private var weeklyChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Last 7 Days")
                .font(.headline)

            let history = dataStore.exposureHistory(days: 7)
            let maxSED = max(history.map(\.sed).max() ?? 1, dataStore.profile.skinType.dangerThresholdSED)

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(history, id: \.date) { entry in
                    VStack(spacing: 4) {
                        Text(String(format: "%.1f", entry.sed))
                            .font(.system(size: 9, design: .rounded))
                            .foregroundColor(.secondary)

                        RoundedRectangle(cornerRadius: 4)
                            .fill(barColor(sed: entry.sed))
                            .frame(height: max(4, CGFloat(entry.sed / maxSED) * 120))

                        Text(shortDay(entry.date))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 160)

            // Threshold line indicator
            HStack {
                Rectangle()
                    .fill(Color.red.opacity(0.5))
                    .frame(height: 1)
                Text("Danger threshold")
                    .font(.caption2)
                    .foregroundColor(.red.opacity(0.7))
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
    }

    private var statsCard: some View {
        VStack(spacing: 12) {
            Text("Your Profile")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                StatBox(
                    label: "Skin Type",
                    value: dataStore.profile.skinType.displayName,
                    icon: "person.fill"
                )
                StatBox(
                    label: "Daily Limit",
                    value: String(format: "%.1f SED", dataStore.profile.skinType.dangerThresholdSED),
                    icon: "shield.fill"
                )
            }

            HStack {
                StatBox(
                    label: "SPF",
                    value: dataStore.profile.currentSPF.map { "SPF \($0)" } ?? "None",
                    icon: "drop.fill"
                )
                StatBox(
                    label: "Med. Sensitive",
                    value: dataStore.profile.isPhotosensitiveMedication ? "Yes" : "No",
                    icon: "pills.fill"
                )
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
    }

    private func barColor(sed: Double) -> Color {
        let threshold = dataStore.profile.skinType.dangerThresholdSED
        let ratio = sed / threshold
        switch ratio {
        case 0..<0.4:  return .green
        case 0.4..<0.7: return .yellow
        case 0.7..<1.0: return .orange
        default:        return .red
        }
    }

    private func shortDay(_ dateString: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: dateString) else { return dateString }
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEE"
        return dayFormatter.string(from: date)
    }
}

struct StatBox: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundColor(.orange)
            Text(value)
                .font(.system(.caption, design: .rounded))
                .fontWeight(.semibold)
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.1)))
    }
}
