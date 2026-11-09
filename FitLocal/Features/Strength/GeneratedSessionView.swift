import SwiftUI
import SwiftData

@MainActor
struct GeneratedSessionView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Query(sort: \SetRecord.date, order: .reverse) private var allSets: [SetRecord]

    @State private var exercises: [Exercise] = []
    @State private var hasGenerated = false

    private var recentHistory: [TrainedMuscle] {
        let cutoff = Date().addingTimeInterval(-SessionGenerator.recoveryWindow)
        return allSets
            .filter { $0.date >= cutoff }
            .compactMap { set in
                MuscleGroup(rawValue: set.muscleRaw).map { TrainedMuscle(muscle: $0, date: set.date) }
            }
    }

    private var blocked: [MuscleGroup] {
        let set = SessionGenerator.recentlyTrained(recentHistory, now: Date())
        return MuscleGroup.allCases.filter { set.contains($0) }
    }

    private var modeText: String {
        let s = settings.settings
        if s.mode == .gym { return "Gym · full equipment" }
        return s.hasDumbbells ? "Home · bodyweight + dumbbells" : "Home · bodyweight only"
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Mode", value: modeText)
                if blocked.isEmpty {
                    Text("No muscle groups trained in the last 48 hours.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("Skipping muscle groups trained in the last 48 hours: \(blocked.map { $0.label }.joined(separator: ", ")).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } footer: {
                Text("Rule-based: strength exercises available for your mode and equipment, one per muscle group, up to 5.")
            }

            Section("Exercises") {
                if exercises.isEmpty {
                    Text("No exercises fit right now. Every available muscle group was trained in the last 48 hours, or no equipment matches. Try an interval session or switch mode.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(exercises) { exercise in
                        VStack(alignment: .leading) {
                            ExerciseRow(exercise: exercise)
                            if let range = exercise.repRange {
                                Text("3 sets × \(range.label)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 44)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Generated session")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    regenerate()
                } label: {
                    Label("Shuffle", systemImage: "shuffle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            NavigationLink {
                StrengthSessionView(initialExercises: exercises)
            } label: {
                Label("Start session", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(exercises.isEmpty)
            .padding()
            .background(.bar)
        }
        .onAppear {
            if !hasGenerated {
                regenerate()
                hasGenerated = true
            }
        }
        .onChange(of: settings.settings.mode) { _, _ in regenerate() }
        .onChange(of: settings.settings.hasDumbbells) { _, _ in regenerate() }
    }

    private func regenerate() {
        exercises = SessionGenerator.generate(from: ExerciseLibrary.all,
                                              mode: settings.settings.mode,
                                              hasDumbbells: settings.settings.hasDumbbells,
                                              history: recentHistory)
    }
}
