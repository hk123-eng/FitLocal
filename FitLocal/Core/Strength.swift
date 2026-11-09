import Foundation

enum StrengthMath {
    /// Epley: 1RM = weight x (1 + reps / 30)
    static func epley1RM(weight: Double, reps: Double) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        return weight * (1 + reps / 30.0)
    }

    /// effectiveReps = reps + (10 - RPE). RPE is clamped to 1...10; nil RPE means no adjustment.
    static func effectiveReps(reps: Int, rpe: Double?) -> Double {
        guard let rpe else { return Double(reps) }
        let clamped = min(10, max(1, rpe))
        return Double(reps) + (10 - clamped)
    }

    /// Estimated 1RM using RPE-adjusted reps in the Epley formula.
    static func estimated1RM(weight: Double, reps: Int, rpe: Double?) -> Double {
        guard reps > 0 else { return 0 }
        return epley1RM(weight: weight, reps: effectiveReps(reps: reps, rpe: rpe))
    }
}

enum ProgressionAction: Equatable {
    case noData
    case keepWeightAddReps
    case increaseWeight
    /// All sets hit the top of the range but load can't be increased (bodyweight etc.).
    case makeHarder
}

struct ProgressionSuggestion: Equatable {
    let action: ProgressionAction
    let weightKg: Double
    let targetReps: Int
}

/// Double progression: keep the weight until all sets reach the top of the rep range,
/// then add the smallest increment and reset to the bottom of the range.
enum DoubleProgression {
    static func suggest(lastWeightKg: Double, lastReps: [Int], range: RepRange,
                        incrementKg: Double) -> ProgressionSuggestion {
        guard !lastReps.isEmpty else {
            return ProgressionSuggestion(action: .noData, weightKg: lastWeightKg, targetReps: range.lower)
        }
        if lastReps.allSatisfy({ $0 >= range.upper }) {
            if incrementKg > 0 {
                return ProgressionSuggestion(action: .increaseWeight,
                                             weightKg: lastWeightKg + incrementKg,
                                             targetReps: range.lower)
            }
            return ProgressionSuggestion(action: .makeHarder, weightKg: lastWeightKg, targetReps: range.lower)
        }
        let weakest = lastReps.min() ?? range.lower
        let target = min(range.upper, max(range.lower, weakest + 1))
        return ProgressionSuggestion(action: .keepWeightAddReps, weightKg: lastWeightKg, targetReps: target)
    }
}

enum DeloadPolicy {
    /// Suggest a deload every Nth training week.
    static let everyNthWeek = 4

    /// 1-based training week counted from the first logged strength session.
    static func trainingWeek(firstSessionDate: Date?, now: Date, calendar: Calendar = .current) -> Int {
        guard let first = firstSessionDate else { return 1 }
        let start = calendar.startOfDay(for: first)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        return max(0, days) / 7 + 1
    }

    static func isDeloadWeek(_ week: Int, every n: Int = everyNthWeek) -> Bool {
        n > 0 && week > 0 && week % n == 0
    }
}

struct TrainedMuscle: Equatable {
    let muscle: MuscleGroup
    let date: Date
}

/// Rule-based strength session generator.
enum SessionGenerator {
    static let recoveryWindow: TimeInterval = 48 * 3600

    static func recentlyTrained(_ history: [TrainedMuscle], now: Date) -> Set<MuscleGroup> {
        Set(history
            .filter { $0.date <= now && now.timeIntervalSince($0.date) < recoveryWindow }
            .map { $0.muscle })
    }

    /// Strength exercises available for the mode/equipment, excluding muscles trained in the
    /// last 48 h, one exercise per muscle group, preferring exercises native to the mode.
    static func generate(from library: [Exercise], mode: TrainingMode, hasDumbbells: Bool,
                         history: [TrainedMuscle], now: Date = Date(),
                         maxExercises: Int = 5, shuffle: Bool = true) -> [Exercise] {
        let blocked = recentlyTrained(history, now: now)
        var candidates = library.filter {
            $0.type == .strength
                && $0.isAvailable(mode: mode, hasDumbbells: hasDumbbells)
                && !blocked.contains($0.muscle)
        }
        if shuffle { candidates.shuffle() }
        let ordered = candidates.filter { $0.nativeMode == mode } + candidates.filter { $0.nativeMode != mode }

        var used = Set<MuscleGroup>()
        var result: [Exercise] = []
        for exercise in ordered where !used.contains(exercise.muscle) {
            result.append(exercise)
            used.insert(exercise.muscle)
            if result.count >= maxExercises { break }
        }
        return result
    }
}
