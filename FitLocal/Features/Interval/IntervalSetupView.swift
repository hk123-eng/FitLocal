import SwiftUI

struct IntervalRunConfig: Identifiable {
    let id = UUID()
    let preset: IntervalPreset
    let workMET: Double
    let restMET: Double
}

@MainActor
struct IntervalSetupView: View {
    let preset: IntervalPreset
    @EnvironmentObject private var settings: SettingsStore

    @State private var workMETOverride: Double?
    @State private var restMETOverride: Double?
    @State private var runConfig: IntervalRunConfig?

    private var workMET: Double { workMETOverride ?? preset.workMET }
    private var restMET: Double { restMETOverride ?? preset.restMET ?? settings.settings.restMET }

    private var fullSessionKcal: Double {
        PhaseMath.metKcal(phases: preset.phases(), elapsed: preset.totalDuration,
                          workMET: workMET, restMET: restMET,
                          warmUpMET: preset.warmUpMET, coolDownMET: preset.coolDownMET,
                          weightKg: settings.settings.weightKg)
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Structure", value: preset.summary)
                LabeledContent("Warm-up", value: Format.duration(preset.warmUp))
                LabeledContent("Cool-down", value: Format.duration(preset.coolDown))
                LabeledContent("Total time", value: Format.duration(preset.totalDuration))
                LabeledContent("Calories, full session", value: Format.kcalEstimate(fullSessionKcal))
                if let note = preset.note {
                    Text(note).font(.callout).foregroundStyle(.secondary)
                }
            }

            if preset.id == IntervalPreset.norwegian4x4.id {
                Section("Heart-rate targets") {
                    let maxHR = CalorieCalculator.maxHeartRate(age: settings.settings.age)
                    LabeledContent("Estimated max HR", value: "\(Int(maxHR.rounded())) bpm")
                    LabeledContent("Work (90–95%)", value: "\(Int((0.90 * maxHR).rounded()))–\(Int((0.95 * maxHR).rounded())) bpm")
                    Text("Max HR is estimated as 208 − 0.7 × age. This app can't read live heart rate on iPhone alone, so use a watch or chest strap's own display, or go by effort: hard, but sustainable for 4 minutes.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            Section {
                Stepper(value: Binding(get: { workMET }, set: { workMETOverride = $0 }), in: 2...15, step: 0.5) {
                    LabeledContent("Work MET", value: Format.number(workMET))
                }
                Stepper(value: Binding(get: { restMET }, set: { restMETOverride = $0 }), in: 1...8, step: 0.5) {
                    LabeledContent(preset.restMET == nil ? "Rest MET" : "Recovery MET", value: Format.number(restMET))
                }
            } header: {
                Text("Calorie estimate settings")
            } footer: {
                Text("Calories are estimated with the MET method: MET × 3.5 × weight (kg) ÷ 200 × minutes. Warm-up uses MET \(Format.number(preset.warmUpMET)) and cool-down MET \(Format.number(preset.coolDownMET)).")
            }

            Section("Phases") {
                ForEach(preset.phases()) { phase in
                    HStack {
                        Text(phase.kind == .work || phase.kind == .rest ? "\(phase.round). \(phase.label)" : phase.label)
                        Spacer()
                        Text(Format.duration(phase.duration)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .foregroundStyle(phase.kind == .work ? Color.primary : Color.secondary)
                }
            }
        }
        .navigationTitle(preset.name)
        .safeAreaInset(edge: .bottom) {
            Button {
                let config = IntervalRunConfig(preset: preset, workMET: workMET, restMET: restMET)
                let wantsNotifications = settings.settings.phaseNotifications
                Task { @MainActor in
                    if wantsNotifications {
                        _ = await PhaseNotifications.requestPermission()
                    }
                    runConfig = config
                }
            } label: {
                Label("Start", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .padding()
            .background(.bar)
        }
        .fullScreenCover(item: $runConfig) { config in
            IntervalRunView(config: config, notificationsEnabled: settings.settings.phaseNotifications)
                .environmentObject(settings)
        }
    }
}
