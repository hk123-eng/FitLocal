import SwiftUI

@MainActor
struct ProfileView: View {
    let isOnboarding: Bool

    @EnvironmentObject private var settings: SettingsStore
    @State private var healthMessage: String?
    @State private var healthStatus = ""
    @State private var isRequestingHealth = false

    private var units: UnitSystem { settings.settings.units }

    private var weightBinding: Binding<Double> {
        Binding(
            get: { units.displayWeight(fromKg: settings.settings.weightKg) },
            set: { newValue in
                let kg = units.kilograms(fromDisplay: newValue)
                settings.settings.weightKg = min(350, max(25, kg))
            }
        )
    }

    private var healthBinding: Binding<Bool> {
        Binding(
            get: { settings.settings.healthKitEnabled },
            set: { enabled in
                if enabled {
                    enableHealth()
                } else {
                    settings.settings.healthKitEnabled = false
                }
            }
        )
    }

    var body: some View {
        Form {
            Section {
                Picker("Units", selection: $settings.settings.units) {
                    ForEach(UnitSystem.allCases) { unit in
                        Text(unit.label).tag(unit)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Weight")
                    Spacer()
                    TextField("Weight", value: weightBinding, format: .number.precision(.fractionLength(0...1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 90)
                    Text(units.weightSymbol).foregroundStyle(.secondary)
                }

                Stepper(value: $settings.settings.age, in: 13...100) {
                    LabeledContent("Age", value: "\(settings.settings.age)")
                }

                Picker("Sex", selection: $settings.settings.sex) {
                    ForEach(Sex.allCases) { sex in
                        Text(sex.label).tag(sex)
                    }
                }
            } header: {
                Text("Body")
            } footer: {
                Text("Used only for calorie estimates and heart-rate targets. Stored on this iPhone.")
            }

            Section {
                let maxHR = CalorieCalculator.maxHeartRate(age: settings.settings.age)
                LabeledContent("Estimated max heart rate", value: "\(Int(maxHR.rounded())) bpm")
            } footer: {
                Text("Estimated as 208 − 0.7 × age. Your real maximum may differ.")
            }

            if isOnboarding {
                Section {
                    Button("Continue") {
                        settings.settings.hasCompletedProfile = true
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                Section("Timer cues") {
                    Toggle("Spoken cues", isOn: $settings.settings.voiceCues)
                    Toggle("Haptics", isOn: $settings.settings.hapticCues)
                    Toggle("Notifications when locked", isOn: $settings.settings.phaseNotifications)
                }

                Section {
                    Stepper(value: $settings.settings.restMET, in: 1...6, step: 0.5) {
                        LabeledContent("HIIT rest MET", value: Format.number(settings.settings.restMET))
                    }
                } header: {
                    Text("Calorie estimates")
                } footer: {
                    Text("MET used for rest periods between HIIT work intervals (default \(Format.number(METReference.defaultRest))). Work intervals use the preset's work MET. All calorie numbers are estimates.")
                }

                Section {
                    Toggle("Save workouts to Apple Health", isOn: healthBinding)
                        .disabled(isRequestingHealth)
                    LabeledContent("Write permission", value: healthStatus)
                    if let healthMessage {
                        Text(healthMessage).font(.footnote).foregroundStyle(.red)
                    }
                } header: {
                    Text("Apple Health (optional)")
                } footer: {
                    Text("When on, finished workouts can be saved to Health with their estimated active energy, and any heart-rate data already in Health (for example from an Apple Watch) is used for the heart-rate calorie method. An iPhone on its own does not measure heart rate.")
                }

                Section("Safety") {
                    NavigationLink("Health disclaimer") {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                ForEach(HealthDisclaimer.paragraphs, id: \.self) { Text($0) }
                            }
                            .padding()
                        }
                        .navigationTitle(HealthDisclaimer.title)
                    }
                }

                Section("About") {
                    Text("FitLocal stores everything on this iPhone. No account, no server, no analytics.")
                        .font(.footnote)
                    LabeledContent("Deload suggestion", value: "Every \(DeloadPolicy.everyNthWeek)th week")
                }
            }
        }
        .navigationTitle(isOnboarding ? "Your profile" : "Profile")
        .onAppear {
            healthStatus = HealthKitService.shared.writeStatusText
        }
    }

    private func enableHealth() {
        isRequestingHealth = true
        Task { @MainActor in
            do {
                try await HealthKitService.shared.requestAuthorization()
                settings.settings.healthKitEnabled = true
                healthMessage = nil
            } catch {
                settings.settings.healthKitEnabled = false
                healthMessage = error.localizedDescription
            }
            healthStatus = HealthKitService.shared.writeStatusText
            isRequestingHealth = false
        }
    }
}
