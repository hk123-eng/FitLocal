import SwiftUI

@MainActor
struct TrainView: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Mode", selection: $settings.settings.mode) {
                        ForEach(TrainingMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    if settings.settings.mode == .home {
                        Toggle("I have dumbbells", isOn: $settings.settings.hasDumbbells)
                    }
                } footer: {
                    Text(settings.settings.mode == .home
                         ? "Home: bodyweight exercises, plus dumbbells if you have them."
                         : "Gym: full equipment (barbell, cables, machines, kettlebells, cardio machines).")
                }

                Section("Interval sessions") {
                    ForEach(IntervalPreset.all) { preset in
                        NavigationLink {
                            IntervalSetupView(preset: preset)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: preset.symbol)
                                    .font(.title3)
                                    .frame(width: 32)
                                    .foregroundStyle(.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                    Text("\(preset.summary) · \(Format.duration(preset.totalDuration)) total")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Strength") {
                    NavigationLink {
                        GeneratedSessionView()
                    } label: {
                        Label("Generate a session", systemImage: "wand.and.stars")
                    }
                    NavigationLink {
                        StrengthSessionView(initialExercises: [])
                    } label: {
                        Label("Start an empty session", systemImage: "dumbbell")
                    }
                }
            }
            .navigationTitle("Train")
        }
    }
}
