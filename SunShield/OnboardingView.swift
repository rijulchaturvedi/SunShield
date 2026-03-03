import SwiftUI

/// Full-screen onboarding flow on iPhone.
/// Collects skin type, medication status, and requests location permission.
struct OnboardingView: View {

    @EnvironmentObject var dataStore: DataStore
    @State private var selectedType: FitzpatrickType = .typeII
    @State private var isPhotosensitive = false
    @State private var currentPage = 0

    private let locationManager = LocationManager()

    var body: some View {
        TabView(selection: $currentPage) {
            welcomePage.tag(0)
            skinTypePage.tag(1)
            medicationPage.tag(2)
            locationPage.tag(3)
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .background(Color.black.ignoresSafeArea())
    }

    // MARK: - Page 1: Welcome

    private var welcomePage: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "sun.max.trianglebadge.exclamationmark.fill")
                .font(.system(size: 64))
                .foregroundStyle(.orange, .yellow)

            Text("SunShield")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            Text("Track your UV exposure.\nProtect your skin.")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Spacer()

            Button("Get Started") {
                withAnimation { currentPage = 1 }
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.large)

            Spacer().frame(height: 40)
        }
        .padding()
    }

    // MARK: - Page 2: Skin Type

    private var skinTypePage: some View {
        VStack(spacing: 16) {
            Text("What's your skin type?")
                .font(.title2.bold())
                .foregroundColor(.white)
                .padding(.top, 32)

            Text("This helps us calculate your safe UV exposure limit.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(FitzpatrickType.allCases) { skinType in
                        SkinTypeCard(
                            skinType: skinType,
                            isSelected: selectedType == skinType
                        ) {
                            selectedType = skinType
                        }
                    }
                }
                .padding(.horizontal)
            }

            Button("Continue") {
                withAnimation { currentPage = 2 }
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.large)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Page 3: Medications

    private var medicationPage: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "pills.fill")
                .font(.system(size: 48))
                .foregroundColor(.cyan)

            Text("Photosensitive Medications?")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text("Some medications (retinoids, certain antibiotics, diuretics) increase UV sensitivity. We'll adjust your thresholds accordingly.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Toggle("I take photosensitive medication", isOn: $isPhotosensitive)
                .tint(.orange)
                .padding(.horizontal, 32)
                .foregroundColor(.white)

            Spacer()

            Button("Continue") {
                withAnimation { currentPage = 3 }
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.large)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Page 4: Location Permission

    private var locationPage: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "location.fill")
                .font(.system(size: 48))
                .foregroundColor(.blue)

            Text("Enable Location")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text("SunShield uses your location to automatically detect when you're outdoors and fetch real-time UV index data. Your location stays on-device and is never shared.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Spacer()

            Button("Allow Location & Start") {
                locationManager.requestAuthorization()
                completeOnboarding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.large)

            Button("Skip for Now") {
                completeOnboarding()
            }
            .foregroundColor(.secondary)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Complete

    private func completeOnboarding() {
        dataStore.profile = SkinProfile(
            skinType: selectedType,
            currentSPF: nil,
            isPhotosensitiveMedication: isPhotosensitive,
            sunscreenAppliedAt: nil
        )
        dataStore.isOnboarded = true
    }
}

// MARK: - Skin Type Card

struct SkinTypeCard: View {
    let skinType: FitzpatrickType
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text(skinType.emoji)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(skinType.displayName)
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(skinType.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.orange)
                        .font(.title3)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.orange.opacity(0.15) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 1.5)
            )
        }
    }
}
