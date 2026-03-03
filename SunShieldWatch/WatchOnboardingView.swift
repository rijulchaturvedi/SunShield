import SwiftUI

/// Quick onboarding on the Watch. Lets user pick their skin type.
struct WatchOnboardingView: View {

    @EnvironmentObject var dataStore: DataStore
    @State private var selectedType: FitzpatrickType = .typeII

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Welcome to SunShield")
                    .font(.system(.headline, design: .rounded))
                    .multilineTextAlignment(.center)

                Text("Select your skin type:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                ForEach(FitzpatrickType.allCases) { skinType in
                    Button {
                        selectedType = skinType
                    } label: {
                        HStack {
                            Text(skinType.emoji)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(skinType.displayName)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                Text(shortDescription(for: skinType))
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if selectedType == skinType {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                Button("Continue") {
                    dataStore.profile = SkinProfile(
                        skinType: selectedType,
                        currentSPF: nil,
                        isPhotosensitiveMedication: false,
                        sunscreenAppliedAt: nil
                    )
                    dataStore.isOnboarded = true
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .padding(.top, 8)
            }
            .padding(.horizontal, 4)
        }
    }

    private func shortDescription(for type: FitzpatrickType) -> String {
        switch type {
        case .typeI:   return "Always burns"
        case .typeII:  return "Burns easily"
        case .typeIII: return "Sometimes burns"
        case .typeIV:  return "Rarely burns"
        case .typeV:   return "Very rarely burns"
        case .typeVI:  return "Never burns"
        }
    }
}
