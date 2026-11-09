import SwiftUI
import SwiftData

@MainActor
struct StrengthSessionView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \SetRecord.date, order: .reverse) private var allSets: [SetRecord]
    @Query(sort: \WorkoutRecord.startDate) private var allWorkouts: [WorkoutRecord]

    @State private var entries: [StrengthEntry]
    @State private var startDate: Date?
    @State private var showPicker = false
    @State private var showCancelConfirm = false
    @State private var finishedRecord: WorkoutRecord?

    init(initialExercises: [Exercise]) {
        _entries = State(initialValue: initialExercises.map { StrengthEntry(exercise: $0, sets: []) })
    }

    private var units: UnitSystem { settings.settings.units }

    private var trainingWeek: Int {
        let first = allWorkouts.first(where: { $0.kind == .strength })?.startDate
        return DeloadPolicy.trainingWeek(firstSessionDate: first, now: Date())
    }

    private var hasLoggedSets: Bool {
        entries.contains { entry in entry.sets.contains { $0.reps > 0 } }
    }

    var body: some View {
        List {
            Section {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = context.date.timeIntervalSince(startDate ?? context.date)
                    let kcal = CalorieCalculator.metKcal(met: METReference.resistanceTraining,
                                                         weightKg: settings.settings.weightKg,
                                                         minutes: elapsed / 60)
                    HStack {
                        Label(Format.duration(elapsed), systemImage: "clock")
                            .monospacedDigit()
                        Spacer()
                        Text(Format.kcalEstimate(kcal))
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("Strength calories use the MET method only (MET \(Format.number(METReference.resistanceTraining)), resistance training), based on total session time.")
            }

            if DeloadPolicy.isDeloadWeek(trainingWeek) {
                Section {
                    Label("Training week \(trainingWeek): deload week", systemImage: "arrow.down.circle")
                        .font(.headline)
                    Text("Every \(DeloadPolicy.everyNthWeek)th training week is planned as a lighter week. Suggestion: about half your usual number of sets at roughly 90% of your usual weights. Progression suggestions below don't include this reduction.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            ForEach($entries) { $entry in
                Section {
                    Text(hintText(for: entry.exercise))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach($entry.sets) { $loggedSet in
                        SetRow(number: (entry.sets.firstIndex { $0.id == loggedSet.id } ?? 0) + 1,
                               loggedSet: $loggedSet,
                               units: units,
                               isBodyweight: entry.exercise.equipment == .bodyweight
                                || entry.exercise.equipment == .pullUpBar)
                    }
                    .onDelete { offsets in
                        $entry.sets.wrappedValue.remove(atOffsets: offsets)
                    }
                    Button {
                        let newSet = makeNewSet(for: entry)
                        $entry.sets.wrappedValue.append(newSet)
                    } label: {
                        Label("Add set", systemImage: "plus.circle")
                    }
                } header: {
                    HStack {
                        Text(entry.exercise.name)
                        Spacer()
                        Text(entry.exercise.repRange?.label ?? "")
                    }
                }
            }
            .onDelete { offsets in
                entries.remove(atOffsets: offsets)
            }

            Section {
                Button {
                    showPicker = true
                } label: {
                    Label("Add exercise", systemImage: "plus")
                }
            }
        }
        .navigationTitle("Strength")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    if hasLoggedSets { showCancelConfirm = true } else { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Finish") { finish() }
                    .disabled(!hasLoggedSets)
            }
        }
        .confirmationDialog("Discard this session?", isPresented: $showCancelConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { dismiss() }
            Button("Keep logging", role: .cancel) {}
        }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView(mode: settings.settings.mode, hasDumbbells: settings.settings.hasDumbbells) { exercise in
                entries.append(StrengthEntry(exercise: exercise, sets: []))
            }
        }
        .sheet(item: $finishedRecord, onDismiss: { dismiss() }) { record in
            NavigationStack {
                SessionSummaryView(record: record)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { finishedRecord = nil }
                        }
                    }
            }
            .environmentObject(settings)
        }
        .onAppear {
            if startDate == nil { startDate = Date() }
        }
    }

    // MARK: - Helpers

    private func hintText(for exercise: Exercise) -> String {
        let last = StrengthHistory.lastSets(for: exercise.id, in: allSets)
        let rangeText = exercise.repRange?.label ?? "your target reps"
        guard let top = last.map({ $0.weightKg }).max() else {
            return "No history yet. Choose a weight you can lift for \(rangeText) with 1–3 reps left in reserve."
        }
        let repsText = last.filter { abs($0.weightKg - top) < 0.01 }.map { "\($0.reps)" }.joined(separator: "/")
        let lastText = "Last time: \(repsText) reps @ \(Format.weight(kg: top, units: units))."
        guard let suggestion = StrengthHistory.suggestion(for: exercise, lastSets: last, units: units),
              let range = exercise.repRange else {
            return lastText
        }
        switch suggestion.action {
        case .increaseWeight:
            return "\(lastText) All sets reached \(range.upper) → try \(Format.weight(kg: suggestion.weightKg, units: units)) for \(suggestion.targetReps) reps."
        case .keepWeightAddReps:
            return "\(lastText) Stay at \(Format.weight(kg: suggestion.weightKg, units: units)) and aim for \(suggestion.targetReps)+ reps per set."
        case .makeHarder:
            return "\(lastText) All sets reached \(range.upper). Make it harder (slower lowering, a pause, or a harder variation) and restart at \(range.lower) reps."
        case .noData:
            return lastText
        }
    }

    private func makeNewSet(for entry: StrengthEntry) -> LoggedSet {
        if let last = entry.sets.last {
            return LoggedSet(reps: last.reps, weightKg: last.weightKg, rpe: nil)
        }
        let history = StrengthHistory.lastSets(for: entry.exercise.id, in: allSets)
        if let suggestion = StrengthHistory.suggestion(for: entry.exercise, lastSets: history, units: units),
           suggestion.action != .noData {
            return LoggedSet(reps: suggestion.targetReps, weightKg: suggestion.weightKg, rpe: nil)
        }
        return LoggedSet(reps: entry.exercise.repRange?.lower ?? 10, weightKg: 0, rpe: nil)
    }

    private func finish() {
        let end = Date()
        let start = startDate ?? end
        let seconds = max(0, end.timeIntervalSince(start))
        let kcal = CalorieCalculator.metKcal(met: METReference.resistanceTraining,
                                             weightKg: settings.settings.weightKg,
                                             minutes: seconds / 60)
        let logged = entries.filter { entry in entry.sets.contains { $0.reps > 0 } }
        let title = logged.count == 1 ? logged[0].exercise.name : "Strength · \(logged.count) exercises"

        let record = WorkoutRecord(kind: .strength, title: title, mode: settings.settings.mode,
                                   startDate: start, endDate: end)
        record.activeSeconds = seconds
        record.estimatedKcal = kcal
        record.calorieMethodRaw = CalorieMethod.met.rawValue
        modelContext.insert(record)

        var order = 0
        var muscles: [String] = []
        for entry in logged {
            if !muscles.contains(entry.exercise.muscle.rawValue) {
                muscles.append(entry.exercise.muscle.rawValue)
            }
            for loggedSet in entry.sets where loggedSet.reps > 0 {
                let setRecord = SetRecord(exerciseID: entry.exercise.id, exerciseName: entry.exercise.name,
                                          muscle: entry.exercise.muscle, order: order,
                                          reps: loggedSet.reps, weightKg: loggedSet.weightKg,
                                          rpe: loggedSet.rpe, date: end)
                record.sets.append(setRecord)
                order += 1
            }
        }
        record.musclesCSV = muscles.joined(separator: ",")
        try? modelContext.save()
        finishedRecord = record
    }
}
