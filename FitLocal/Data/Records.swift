import Foundation
import SwiftData

enum SessionKind: String, Codable {
    case interval, strength
}

/// One completed workout, stored locally with SwiftData.
@Model
final class WorkoutRecord {
    var id: UUID = UUID()
    var kindRaw: String = "interval"
    var title: String = ""
    var modeRaw: String = "home"
    var startDate: Date = Date()
    var endDate: Date = Date()
    /// Time actually spent training (excludes paused time for interval sessions).
    var activeSeconds: Double = 0
    var workSeconds: Double = 0
    var restSeconds: Double = 0
    var estimatedKcal: Double = 0
    var calorieMethodRaw: String = "met"
    var averageHeartRate: Double?
    /// Comma-separated MuscleGroup raw values trained (strength sessions only).
    var musclesCSV: String = ""
    var savedToHealth: Bool = false
    @Relationship(deleteRule: .cascade, inverse: \SetRecord.workout)
    var sets: [SetRecord] = []

    init(kind: SessionKind, title: String, mode: TrainingMode, startDate: Date, endDate: Date) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.title = title
        self.modeRaw = mode.rawValue
        self.startDate = startDate
        self.endDate = endDate
    }

    var kind: SessionKind { SessionKind(rawValue: kindRaw) ?? .interval }
    var mode: TrainingMode { TrainingMode(rawValue: modeRaw) ?? .home }
    var calorieMethod: CalorieMethod { CalorieMethod(rawValue: calorieMethodRaw) ?? .met }

    var muscles: [MuscleGroup] {
        musclesCSV.split(separator: ",").compactMap { MuscleGroup(rawValue: String($0)) }
    }

    var orderedSets: [SetRecord] {
        sets.sorted { $0.order < $1.order }
    }
}

@Model
final class SetRecord {
    var id: UUID = UUID()
    var exerciseID: String = ""
    var exerciseName: String = ""
    var muscleRaw: String = ""
    var order: Int = 0
    var reps: Int = 0
    var weightKg: Double = 0
    var rpe: Double?
    var date: Date = Date()
    var workout: WorkoutRecord?

    init(exerciseID: String, exerciseName: String, muscle: MuscleGroup, order: Int,
         reps: Int, weightKg: Double, rpe: Double?, date: Date) {
        self.id = UUID()
        self.exerciseID = exerciseID
        self.exerciseName = exerciseName
        self.muscleRaw = muscle.rawValue
        self.order = order
        self.reps = reps
        self.weightKg = weightKg
        self.rpe = rpe
        self.date = date
    }

    var estimated1RM: Double {
        StrengthMath.estimated1RM(weight: weightKg, reps: reps, rpe: rpe)
    }
}
