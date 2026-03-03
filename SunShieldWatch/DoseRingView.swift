import SwiftUI

/// Circular gauge showing cumulative UV dose as a filling ring.
/// Green → Yellow → Orange → Red as dose percentage increases.
struct DoseRingView: View {

    let percentage: Double
    let uvIndex: Double
    let riskLevel: UVDoseEngine.RiskLevel

    private var clampedPercentage: Double {
        min(max(percentage, 0), 1.5) // Allow overflow past 100% to show over-exposure
    }

    private var ringColor: Color {
        switch clampedPercentage {
        case 0..<0.4:   return .green
        case 0.4..<0.6: return .yellow
        case 0.6..<0.85: return .orange
        default:         return .red
        }
    }

    var body: some View {
        ZStack {
            // Background ring
            Circle()
                .stroke(
                    Color.gray.opacity(0.2),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )

            // Dose progress ring
            Circle()
                .trim(from: 0, to: min(clampedPercentage, 1.0))
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.5), value: clampedPercentage)

            // Over-exposure indicator: second ring layer in red
            if clampedPercentage > 1.0 {
                Circle()
                    .trim(from: 0, to: clampedPercentage - 1.0)
                    .stroke(
                        Color.red.opacity(0.5),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: clampedPercentage)
            }

            // Center content
            VStack(spacing: 0) {
                Text(String(format: "%.0f", uvIndex))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(ringColor)

                Text("UV Index")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)

                Text(percentageText)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(ringColor)
                    .padding(.top, 2)
            }
        }
        .padding(8)
    }

    private var percentageText: String {
        let pct = Int(min(clampedPercentage * 100, 150))
        return "\(pct)% of limit"
    }
}

#Preview {
    DoseRingView(
        percentage: 0.65,
        uvIndex: 7,
        riskLevel: .high
    )
}
