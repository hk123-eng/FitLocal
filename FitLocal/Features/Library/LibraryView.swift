import SwiftUI

@MainActor
struct LibraryView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var typeFilter: ExerciseType?
    @State private var showAll = false

    private var exercises: [Exercise] {
        ExerciseLibrary.all.filter { exercise in
            let modeOK = showAll || exercise.isAvailable(mode: settings.settings.mode,
                                                          hasDumbbells: settings.settings.hasDumbbells)
            let typeOK = typeFilter == nil || exercise.type == typeFilter
            return modeOK && typeOK
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Type", selection: $typeFilter) {
                        Text("All").tag(ExerciseType?.none)
                        ForEach(ExerciseType.allCases) { type in
                            Text(type.label).tag(ExerciseType?.some(type))
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Show all 30 exercises", isOn: $showAll)
                } footer: {
                    Text(showAll ? "Showing every exercise." : "Showing exercises available in \(settings.settings.mode.label) mode.")
                }

                ForEach(MuscleGroup.allCases) { muscle in
                    let items = exercises.filter { $0.muscle == muscle }
                    if !items.isEmpty {
                        Section(muscle.label) {
                            ForEach(items) { exercise in
                                NavigationLink {
                                    ExerciseDetailView(exercise: exercise)
                                } label: {
                                    ExerciseRow(exercise: exercise)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Exercises")
        }
    }
}

@MainActor
struct ExerciseDetailView: View {
    let exercise: Exercise
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        List {
            Section {
                HStack {
                    Spacer()
                    Image(systemName: exercise.symbol)
                        .font(.system(size: 64))
                        .foregroundStyle(.tint)
                        .padding()
                    Spacer()
                }
                LabeledContent("Equipment", value: exercise.equipment.label)
                LabeledContent("Muscle group", value: exercise.muscle.label)
                LabeledContent("Type", value: exercise.type.label)
                LabeledContent("Best suited to", value: exercise.nativeMode.label)
                if let range = exercise.repRange {
                    LabeledContent("Rep range", value: range.label)
                }
                LabeledContent("MET", value: Format.number(exercise.met))
                LabeledContent("Calories per 10 min",
                               value: Format.kcalEstimate(CalorieCalculator.metKcal(met: exercise.met,
                                                                                    weightKg: settings.settings.weightKg,
                                                                                    minutes: 10)))
            }

            Section("How to do it") {
                ForEach(Array(exercise.instructions.enumerated()), id: \.offset) { item in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(item.offset + 1).")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Text(item.element)
                    }
                }
            }
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
