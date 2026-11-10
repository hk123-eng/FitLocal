import SwiftUI

struct LoggedSet: Identifiable, Equatable {
    let id = UUID()
    var reps: Int
    var weightKg: Double
    var rpe: Double?
}

struct StrengthEntry: Identifiable, Equatable {
    let id = UUID()
    let exercise: Exercise
    var sets: [LoggedSet]
}

enum StrengthHistory {
    /// Sets from the most recent workout that included this exercise.
    static func lastSets(for exerciseID: String, in sets: [SetRecord]) -> [SetRecord] {
        let matching = sets.filter { $0.exerciseID == exerciseID }
        guard let latest = matching.max(by: { $0.date < $1.date }) else { return [] }
        let workoutID = latest.workout?.id
        return matching
            .filter { $0.workout?.id == workoutID }
            .sorted { $0.order < $1.order }
    }

    /// Double-progression suggestion based on the sets done at the top weight last time.
    static func suggestion(for exercise: Exercise, lastSets: [SetRecord], units: UnitSystem) -> ProgressionSuggestion? {
        guard let range = exercise.repRange else { return nil }
        let increment = exercise.equipment.smallestIncrementKg(units: units)
        guard let topWeight = lastSets.map({ $0.weightKg }).max() else {
            return DoubleProgression.suggest(lastWeightKg: 0, lastReps: [], range: range, incrementKg: increment)
        }
        let reps = lastSets.filter { abs($0.weightKg - topWeight) < 0.01 }.map { $0.reps }
        return DoubleProgression.suggest(lastWeightKg: topWeight, lastReps: reps, range: range, incrementKg: increment)
    }
}

@MainActor
struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: exercise.symbol)
                .font(.title3)
                .frame(width: 32)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                Text("\(exercise.equipment.label) · \(exercise.muscle.label) · \(exercise.type.label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

@MainActor
struct SetRow: View {
    let number: Int
    @Binding var loggedSet: LoggedSet
    let units: UnitSystem
    let isBodyweight: Bool

    static let rpeValues: [Double] = Array(stride(from: 6.0, through: 10.0, by: 0.5))

    private var weightBinding: Binding<Double> {
        Binding(
            get: { units.displayWeight(fromKg: loggedSet.weightKg) },
            set: { loggedSet.weightKg = max(0, units.kilograms(fromDisplay: $0)) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Stepper(value: $loggedSet.reps, in: 0...100) {
                Text("Set \(number): \(loggedSet.reps) reps")
            }
            HStack {
                TextField(isBodyweight ? "Added load" : "Weight", value: weightBinding,
                          format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 100)
                Text(isBodyweight ? "\(units.weightSymbol) added" : units.weightSymbol)
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("RPE", selection: $loggedSet.rpe) {
                    Text("RPE –").tag(Double?.none)
                    ForEach(Self.rpeValues, id: \.self) { value in
                        Text("RPE \(Format.number(value))").tag(Double?.some(value))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            if loggedSet.weightKg > 0 && loggedSet.reps > 0 {
                let oneRM = StrengthMath.estimated1RM(weight: loggedSet.weightKg, reps: loggedSet.reps, rpe: loggedSet.rpe)
                Text("Estimated 1RM: \(Format.weight(kg: oneRM, units: units))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

@MainActor
struct ExercisePickerView: View {
    let mode: TrainingMode
    let hasDumbbells: Bool
    let onPick: (Exercise) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(MuscleGroup.allCases) { muscle in
                    let items = ExerciseLibrary.all.filter {
                        $0.type == .strength && $0.muscle == muscle
                            && $0.isAvailable(mode: mode, hasDumbbells: hasDumbbells)
                    }
                    if !items.isEmpty {
                        Section(muscle.label) {
                            ForEach(items) { exercise in
                                Button {
                                    onPick(exercise)
                                    dismiss()
                                } label: {
                                    ExerciseRow(exercise: exercise)
                                }
                                .foregroundStyle(Color.primary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
