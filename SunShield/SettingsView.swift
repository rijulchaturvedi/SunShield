import SwiftUI

/// Settings screen for updating skin profile, SPF, and app preferences.
struct SettingsView: View {

    @EnvironmentObject var dataStore: DataStore
    @EnvironmentObject var engine: UVDoseEngine
    @State private var selectedSkinType: FitzpatrickType = .typeII
    @State private var isPhotosensitive = false
    @State private var spfValue: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                // Skin Type
                Section("Skin Type") {
                    Picker("Fitzpatrick Type", selection: $selectedSkinType) {
                        ForEach(FitzpatrickType.allCases) { type in
                            HStack {
                                Text(type.emoji)
                                Text(type.displayName)
                            }
                            .tag(type)
                        }
                    }

                    Text(selectedSkinType.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Sun Protection
                Section("Sun Protection") {
                    VStack(alignment: .leading) {
                        Text("Current SPF: \(spfValue > 0 ? String(format: "%.0f", spfValue) : "None")")
                        Slider(value: $spfValue, in: 0...100, step: 5)
                            .tint(.orange)
                    }

                    if let appliedAt = dataStore.profile.sunscreenAppliedAt {
                        HStack {
                            Text("Last applied")
                            Spacer()
                            Text(appliedAt, style: .relative)
                                .foregroundColor(.secondary)
                        }

                        if dataStore.profile.sunscreenNeedsReapplication {
                            Label("Time to reapply!", systemImage: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                        }
                    }

                    Button("Log Sunscreen Now") {
                        var profile = dataStore.profile
                        profile.currentSPF = Int(spfValue)
                        profile.sunscreenAppliedAt = Date()
                        dataStore.profile = profile
                        engine.updateProfile(profile)
                    }
                    .tint(.orange)
                }

                // Medications
                Section("Medical") {
                    Toggle("Photosensitive medication", isOn: $isPhotosensitive)
                        .tint(.orange)

                    Text("Medications like retinoids, doxycycline, and certain diuretics can increase UV sensitivity. When enabled, your safe exposure thresholds are halved.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Info
                Section("About Thresholds") {
                    VStack(alignment: .leading, spacing: 8) {
                        thresholdRow("Warning", value: selectedSkinType.warningThresholdSED, color: .yellow)
                        thresholdRow("Danger", value: selectedSkinType.dangerThresholdSED, color: .red)
                        thresholdRow("MED (burn)", value: selectedSkinType.medInSED, color: .purple)
                    }

                    Text("MED = Minimal Erythemal Dose. This is the UV dose at which visible skin reddening begins for your skin type. SunShield alerts you well before this point.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Reset
                Section {
                    Button("Reset Daily Dose") {
                        engine.resetDailyDose()
                    }

                    Button("Reset Onboarding", role: .destructive) {
                        dataStore.isOnboarded = false
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                selectedSkinType = dataStore.profile.skinType
                isPhotosensitive = dataStore.profile.isPhotosensitiveMedication
                spfValue = Double(dataStore.profile.currentSPF ?? 0)
            }
            .onChange(of: selectedSkinType) { newType in
                dataStore.profile.skinType = newType
                engine.updateProfile(dataStore.profile)
            }
            .onChange(of: isPhotosensitive) { newValue in
                dataStore.profile.isPhotosensitiveMedication = newValue
                engine.updateProfile(dataStore.profile)
            }
        }
    }

    private func thresholdRow(_ label: String, value: Double, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
                .font(.caption)
            Spacer()
            Text(String(format: "%.1f SED", value))
                .font(.caption.monospaced())
                .foregroundColor(.secondary)
        }
    }
}
