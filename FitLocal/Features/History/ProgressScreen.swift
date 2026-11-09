import SwiftUI
import SwiftData
import Charts

struct WeekBucket: Identifiable {
    let weekStart: Date
    let kcal: Double
    let sessions: Int
    var id: Date { weekStart }
}

struct OneRMPoint: Identifiable {
    let id: UUID
    let date: Date
    let valueKg: Double
}

struct ExerciseOption: Identifiable, Hashable {
    let id: String
    let name: String
}

@MainActor
struct ProgressScreen: View {
    @EnvironmentObject private var settings: SettingsStore
    @Query(sort: \WorkoutRecord.startDate) private var records: [WorkoutRecord]
    @Query(sort: \SetRecord.date) private var sets: [SetRecord]
    @State private var selectedExerciseID = ""

    private var units: UnitSystem { settings.settings.units }

    private var weeks: [WeekBucket] {
        let calendar = Calendar.current
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<8).reversed().compactMap { offset -> WeekBucket? in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let inWeek = records.filter { $0.startDate >= start && $0.startDate < end }
            return WeekBucket(weekStart: start,
                              kcal: inWeek.reduce(0) { $0 + $1.estimatedKcal },
                              sessions: inWeek.count)
        }
    }

    private var exerciseOptions: [ExerciseOption] {
        var seen = Set<String>()
        var options: [ExerciseOption] = []
        for set in sets where set.weightKg > 0 && !seen.contains(set.exerciseID) {
            seen.insert(set.exerciseID)
            options.append(ExerciseOption(id: set.exerciseID, name: set.exerciseName))
        }
        return options.sorted { $0.name < $1.name }
    }

    private var currentExerciseID: String {
        let options = exerciseOptions
        if options.contains(where: { $0.id == selectedExerciseID }) { return selectedExerciseID }
        return options.first?.id ?? ""
    }

    /// Best RPE-adjusted Epley estimate per workout.
    private func points(for exerciseID: String) -> [OneRMPoint] {
        let relevant = sets.filter { $0.exerciseID == exerciseID && $0.weightKg > 0 && $0.reps > 0 }
        let byWorkout = Dictionary(grouping: relevant) { $0.workout?.id ?? $0.id }
        return byWorkout.compactMap { entry -> OneRMPoint? in
            let key = entry.key
            let group = entry.value
            guard let best = group.map({ $0.estimated1RM }).max(),
                  let date = group.map({ $0.date }).max() else { return nil }
            return OneRMPoint(id: key, date: date, valueKg: best)
        }
        .sorted { $0.date < $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("This week") {
                    LabeledContent("Sessions", value: "\(weeks.last?.sessions ?? 0)")
                    LabeledContent("Calories", value: Format.kcalEstimate(weeks.last?.kcal ?? 0))
                }

                Section {
                    Chart(weeks) { week in
                        BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear),
                                y: .value("kcal (estimate)", week.kcal))
                    }
                    .frame(height: 200)
                } header: {
                    Text("Estimated calories per week")
                } footer: {
                    Text("Last 8 weeks. All calorie values are estimates.")
                }

                Section {
                    let options = exerciseOptions
                    if options.isEmpty {
                        Text("Log strength sets with a weight to see estimated 1RM trends.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Exercise", selection: Binding(get: { currentExerciseID },
                                                              set: { selectedExerciseID = $0 })) {
                            ForEach(options) { option in
                                Text(option.name).tag(option.id)
                            }
                        }
                        let data = points(for: currentExerciseID)
                        if data.count >= 2 {
                            Chart(data) { point in
                                LineMark(x: .value("Date", point.date),
                                         y: .value("Estimated 1RM", units.displayWeight(fromKg: point.valueKg)))
                                PointMark(x: .value("Date", point.date),
                                          y: .value("Estimated 1RM", units.displayWeight(fromKg: point.valueKg)))
                            }
                            .frame(height: 200)
                        } else {
                            Text("Log this exercise in at least 2 sessions to see a trend.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if let best = data.map({ $0.valueKg }).max() {
                            LabeledContent("Best estimated 1RM", value: Format.weight(kg: best, units: units))
                        }
                    }
                } header: {
                    Text("Strength: estimated 1RM (\(units.weightSymbol))")
                } footer: {
                    Text("Epley formula with RPE-adjusted reps: weight × (1 + (reps + 10 − RPE) ÷ 30).")
                }
            }
            .navigationTitle("Progress")
        }
    }
}
