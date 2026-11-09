import Foundation

enum TrainingMode: String, Codable, CaseIterable, Identifiable {
    case home, gym
    var id: String { rawValue }
    var label: String { self == .home ? "Home" : "Gym" }
}

enum Equipment: String, Codable, CaseIterable, Identifiable {
    case bodyweight, dumbbells, barbell, cable, machine, kettlebell, jumpRope, treadmill, pullUpBar
    var id: String { rawValue }

    var label: String {
        switch self {
        case .bodyweight: return "No equipment"
        case .dumbbells: return "Dumbbells"
        case .barbell: return "Barbell"
        case .cable: return "Cable station"
        case .machine: return "Machine"
        case .kettlebell: return "Kettlebell"
        case .jumpRope: return "Jump rope"
        case .treadmill: return "Treadmill"
        case .pullUpBar: return "Pull-up bar"
        }
    }

    /// Smallest practical load increase for double progression, in kilograms.
    /// Returns 0 when load is not adjustable (progress by difficulty instead).
    func smallestIncrementKg(units: UnitSystem) -> Double {
        let lb = 1.0 / UnitSystem.poundsPerKilogram
        switch self {
        case .bodyweight, .jumpRope, .treadmill, .pullUpBar:
            return 0
        case .barbell:
            return units == .metric ? 2.5 : 5 * lb
        case .dumbbells:
            return units == .metric ? 2.0 : 5 * lb
        case .cable, .machine:
            return units == .metric ? 5.0 : 10 * lb
        case .kettlebell:
            return 4.0
        }
    }
}

enum MuscleGroup: String, Codable, CaseIterable, Identifiable {
    case chest, back, shoulders, arms, legs, glutes, core, fullBody
    var id: String { rawValue }
    var label: String {
        switch self {
        case .fullBody: return "Full body"
        default: return rawValue.capitalized
        }
    }
}

enum ExerciseType: String, Codable, CaseIterable, Identifiable {
    case strength, timed, cardio
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

struct RepRange: Equatable, Codable {
    var lower: Int
    var upper: Int
    var label: String { "\(lower)–\(upper) reps" }
}

struct Exercise: Identifiable, Equatable {
    let id: String
    let name: String
    /// Where the exercise is primarily intended to be done.
    let nativeMode: TrainingMode
    let equipment: Equipment
    let muscle: MuscleGroup
    let type: ExerciseType
    /// MET value used for calorie estimates (see METReference).
    let met: Double
    let symbol: String
    /// Rep range for double progression (strength exercises only).
    let repRange: RepRange?
    let instructions: [String]

    /// Home mode = bodyweight, or dumbbells if the user has them. Gym mode = everything.
    func isAvailable(mode: TrainingMode, hasDumbbells: Bool) -> Bool {
        switch mode {
        case .gym:
            return true
        case .home:
            guard nativeMode == .home else { return false }
            return equipment == .bodyweight || (equipment == .dumbbells && hasDumbbells)
        }
    }
}
