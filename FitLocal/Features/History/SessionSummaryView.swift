import SwiftUI
import SwiftData

struct SetGroup: Identifiable {
    let id: String
    let name: String
    var sets: [SetRecord]
}

@MainActor
struct SessionSummaryView: View {
    let record: WorkoutRecord

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.modelContext) private var modelContext
    @State private var healthMessage: String?
    @State private var isSavingToHealth = false

    private var units: UnitSystem { settings.settings.units }

    private var groups: [SetGroup] {
        var result: [SetGroup] = []
        for set in record.orderedSets {
            if let index = result.firstIndex(where: { $0.id == set.exerciseID }) {
                result[index].sets.append(set)
            } else {
                result.append(SetGroup(id: set.exerciseID, name: set.exerciseName, sets: [set]))
            }
        }
        return result
    }

    private var methodExplanation: String {
        switch record.calorieMethod {
        case .heartRate:
            return "Keytel et al. (2005) equation, using your average heart rate for this session from Apple Health, your weight, age and sex."
        case .met:
            if record.kind == .strength {
                return "MET method: 3.5 (resistance training) × 3.5 × weight (kg) ÷ 200 × minutes. The heart-rate method is never used for strength sessions."
            }
            return "MET method with separate work and rest METs. The heart-rate method is used only when Apple Health has heart-rate data for the session averaging at least 57% of your estimated max HR."
        }
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Date", value: record.startDate.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Type", value: record.kind == .strength ? "Strength" : "Intervals")
                LabeledContent("Mode", value: record.mode.label)
                LabeledContent("Active time", value: Format.duration(record.activeSeconds))
                if record.kind == .interval {
                    LabeledContent("Work time", value: Format.duration(record.workSeconds))
                    LabeledContent("Rest time", value: Format.duration(record.restSeconds))
                }
            } header: {
                Text(record.title)
            }

            Section {
                LabeledContent("Calories", value: Format.kcalEstimate(record.estimatedKcal))
                LabeledContent("Method", value: record.calorieMethod.label)
                if let hr = record.averageHeartRate {
                    LabeledContent("Average HR (from Health)", value: "\(Int(hr.rounded())) bpm")
                }
            } header: {
                Text("Calories (estimate)")
            } footer: {
                Text(methodExplanation)
            }

            ForEach(groups) { group in
                Section(group.name) {
                    ForEach(Array(group.sets.enumerated()), id: \.offset) { item in
                        let set = item.element
                        HStack {
                            Text("Set \(item.offset + 1)")
                            Spacer()
                            Text(setText(set))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let best = group.sets.map({ $0.estimated1RM }).max(), best > 0 {
                        LabeledContent("Best estimated 1RM", value: Format.weight(kg: best, units: units))
                    }
                }
            }

            if settings.settings.healthKitEnabled {
                Section("Apple Health") {
                    if record.savedToHealth {
                        Label("Saved to Apple Health", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            saveToHealth()
                        } label: {
                            Label(isSavingToHealth ? "Saving…" : "Save to Apple Health", systemImage: "heart")
                        }
                        .disabled(isSavingToHealth)
                    }
                    if let healthMessage {
                        Text(healthMessage).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Summary")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setText(_ set: SetRecord) -> String {
        var text = "\(set.reps) × \(Format.weight(kg: set.weightKg, units: units))"
        if let rpe = set.rpe {
            text += " · RPE \(Format.number(rpe))"
        }
        return text
    }

    private func saveToHealth() {
        isSavingToHealth = true
        Task { @MainActor in
            do {
                try await HealthKitService.shared.saveWorkout(kind: record.kind,
                                                              start: record.startDate,
                                                              end: record.endDate,
                                                              kcal: record.estimatedKcal)
                record.savedToHealth = true
                try? modelContext.save()
                healthMessage = "Workout and estimated active energy saved."
            } catch {
                healthMessage = error.localizedDescription
            }
            isSavingToHealth = false
        }
    }
}
