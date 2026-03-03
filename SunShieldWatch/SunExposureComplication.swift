import WidgetKit
import SwiftUI

/// Watch face complication showing current UV index and dose status.
struct SunExposureComplicationProvider: TimelineProvider {

    typealias Entry = SunExposureEntry

    func placeholder(in context: Context) -> SunExposureEntry {
        SunExposureEntry(date: Date(), uvIndex: 5, dosePercentage: 0.3)
    }

    func getSnapshot(in context: Context, completion: @escaping (SunExposureEntry) -> Void) {
        completion(SunExposureEntry(date: Date(), uvIndex: 5, dosePercentage: 0.3))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SunExposureEntry>) -> Void) {
        // In production, this would fetch real UV data.
        // Background tasks update these values periodically.
        let store = DataStore.shared
        let todaySED = store.exposureForToday()
        let dangerThreshold = store.profile.skinType.dangerThresholdSED
        let percentage = todaySED / dangerThreshold

        let entry = SunExposureEntry(
            date: Date(),
            uvIndex: 0, // Updated by background refresh
            dosePercentage: percentage
        )

        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct SunExposureEntry: TimelineEntry {
    let date: Date
    let uvIndex: Int
    let dosePercentage: Double
}

// MARK: - Complication Views

struct CircularComplicationView: View {
    let entry: SunExposureEntry

    private var ringColor: Color {
        switch entry.dosePercentage {
        case 0..<0.4:   return .green
        case 0.4..<0.6: return .yellow
        case 0.6..<0.85: return .orange
        default:         return .red
        }
    }

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()

            Gauge(value: min(entry.dosePercentage, 1.0)) {
                Image(systemName: "sun.max.fill")
                    .foregroundColor(ringColor)
            }
            .gaugeStyle(.accessoryCircular)
            .tint(ringColor)
        }
    }
}

struct RectangularComplicationView: View {
    let entry: SunExposureEntry

    var body: some View {
        HStack {
            Image(systemName: "sun.max.fill")
                .foregroundColor(.orange)

            VStack(alignment: .leading) {
                Text("UV \(entry.uvIndex)")
                    .font(.headline)
                Gauge(value: min(entry.dosePercentage, 1.0)) {
                    EmptyView()
                }
                .gaugeStyle(.accessoryLinear)
                .tint(entry.dosePercentage > 0.6 ? .orange : .green)
            }
        }
    }
}

// MARK: - Widget Configuration

struct SunExposureComplication: Widget {
    let kind = "SunExposureComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: kind,
            provider: SunExposureComplicationProvider()
        ) { entry in
            CircularComplicationView(entry: entry)
        }
        .configurationDisplayName("Sun Exposure")
        .description("Track your daily UV dose")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryCorner
        ])
    }
}
