import XCTest
@testable import FitLocal

@MainActor
final class StrengthTests: XCTestCase {
    // MARK: Epley / RPE

    func testEpley() {
        XCTAssertEqual(StrengthMath.epley1RM(weight: 100, reps: 10), 100 * (1 + 10.0 / 30), accuracy: 1e-9)
        XCTAssertEqual(StrengthMath.epley1RM(weight: 60, reps: 5), 70, accuracy: 1e-9)
        XCTAssertEqual(StrengthMath.epley1RM(weight: 0, reps: 5), 0)
        XCTAssertEqual(StrengthMath.epley1RM(weight: 100, reps: 0), 0)
    }

    func testEffectiveReps() {
        XCTAssertEqual(StrengthMath.effectiveReps(reps: 8, rpe: 8), 10, accuracy: 1e-9)
        XCTAssertEqual(StrengthMath.effectiveReps(reps: 5, rpe: 10), 5, accuracy: 1e-9)
        XCTAssertEqual(StrengthMath.effectiveReps(reps: 6, rpe: 7.5), 8.5, accuracy: 1e-9)
        XCTAssertEqual(StrengthMath.effectiveReps(reps: 8, rpe: nil), 8, accuracy: 1e-9)
        // RPE above 10 is clamped to 10 (no negative adjustment)
        XCTAssertEqual(StrengthMath.effectiveReps(reps: 8, rpe: 12), 8, accuracy: 1e-9)
    }

    func testEstimated1RMUsesRPEAdjustedReps() {
        // 100 kg x 8 @ RPE 8 -> 10 effective reps -> 133.33
        XCTAssertEqual(StrengthMath.estimated1RM(weight: 100, reps: 8, rpe: 8), 100 * (1 + 10.0 / 30), accuracy: 1e-9)
        XCTAssertEqual(StrengthMath.estimated1RM(weight: 100, reps: 0, rpe: 8), 0)
    }

    // MARK: Double progression

    private let range = RepRange(lower: 8, upper: 12)

    func testIncreaseWeightWhenAllSetsHitTopOfRange() {
        let s = DoubleProgression.suggest(lastWeightKg: 50, lastReps: [12, 12, 13], range: range, incrementKg: 2.5)
        XCTAssertEqual(s, ProgressionSuggestion(action: .increaseWeight, weightKg: 52.5, targetReps: 8))
    }

    func testKeepWeightWhenAnySetBelowTop() {
        let s = DoubleProgression.suggest(lastWeightKg: 50, lastReps: [12, 11, 10], range: range, incrementKg: 2.5)
        XCTAssertEqual(s, ProgressionSuggestion(action: .keepWeightAddReps, weightKg: 50, targetReps: 11))
    }

    func testTargetNeverBelowBottomOfRange() {
        let s = DoubleProgression.suggest(lastWeightKg: 50, lastReps: [7, 6], range: range, incrementKg: 2.5)
        XCTAssertEqual(s, ProgressionSuggestion(action: .keepWeightAddReps, weightKg: 50, targetReps: 8))
    }

    func testBodyweightTopOfRangeSuggestsHarderVariation() {
        let s = DoubleProgression.suggest(lastWeightKg: 0, lastReps: [20, 20], range: RepRange(lower: 10, upper: 20), incrementKg: 0)
        XCTAssertEqual(s.action, .makeHarder)
        XCTAssertEqual(s.targetReps, 10)
    }

    func testNoHistory() {
        let s = DoubleProgression.suggest(lastWeightKg: 0, lastReps: [], range: range, incrementKg: 2.5)
        XCTAssertEqual(s.action, .noData)
        XCTAssertEqual(s.targetReps, 8)
    }

    func testSmallestIncrements() {
        XCTAssertEqual(Equipment.barbell.smallestIncrementKg(units: .metric), 2.5, accuracy: 1e-9)
        XCTAssertEqual(Equipment.barbell.smallestIncrementKg(units: .imperial), 5 / UnitSystem.poundsPerKilogram, accuracy: 1e-9)
        XCTAssertEqual(Equipment.bodyweight.smallestIncrementKg(units: .metric), 0)
    }

    // MARK: Deload

    func testDeloadEveryFourthWeek() {
        XCTAssertEqual(DeloadPolicy.everyNthWeek, 4)
        XCTAssertFalse(DeloadPolicy.isDeloadWeek(1))
        XCTAssertFalse(DeloadPolicy.isDeloadWeek(3))
        XCTAssertTrue(DeloadPolicy.isDeloadWeek(4))
        XCTAssertTrue(DeloadPolicy.isDeloadWeek(8))
        XCTAssertFalse(DeloadPolicy.isDeloadWeek(0))
        XCTAssertTrue(DeloadPolicy.isDeloadWeek(6, every: 3))
    }

    func testTrainingWeek() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let first = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 10))!
        func day(_ d: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 1, day: d, hour: 18))! }
        XCTAssertEqual(DeloadPolicy.trainingWeek(firstSessionDate: first, now: day(1), calendar: calendar), 1)
        XCTAssertEqual(DeloadPolicy.trainingWeek(firstSessionDate: first, now: day(7), calendar: calendar), 1)
        XCTAssertEqual(DeloadPolicy.trainingWeek(firstSessionDate: first, now: day(8), calendar: calendar), 2)
        XCTAssertEqual(DeloadPolicy.trainingWeek(firstSessionDate: first, now: day(22), calendar: calendar), 4)
        XCTAssertEqual(DeloadPolicy.trainingWeek(firstSessionDate: nil, now: day(22), calendar: calendar), 1)
    }

    // MARK: Session generator

    func testGeneratorRespectsModeAndEquipment() {
        let result = SessionGenerator.generate(from: ExerciseLibrary.all, mode: .home, hasDumbbells: false,
                                               history: [], shuffle: false)
        XCTAssertFalse(result.isEmpty)
        for exercise in result {
            XCTAssertEqual(exercise.equipment, .bodyweight)
            XCTAssertEqual(exercise.nativeMode, .home)
            XCTAssertEqual(exercise.type, .strength)
        }
    }

    func testGeneratorSkipsMusclesTrainedInLast48Hours() {
        let now = Date()
        let history = [
            TrainedMuscle(muscle: .legs, date: now.addingTimeInterval(-24 * 3600)),
            TrainedMuscle(muscle: .chest, date: now.addingTimeInterval(-72 * 3600)),
        ]
        for _ in 0..<20 {
            let result = SessionGenerator.generate(from: ExerciseLibrary.all, mode: .home, hasDumbbells: false,
                                                   history: history, now: now)
            XCTAssertFalse(result.contains { $0.muscle == .legs })
            XCTAssertTrue(result.contains { $0.muscle == .chest }, "chest was trained 72 h ago and should be allowed")
            // Home, no dumbbells, legs blocked: push-up (chest) and glute bridge (glutes) remain.
            XCTAssertEqual(Set(result.map { $0.muscle }), [.chest, .glutes])
        }
    }

    func testGeneratorOneExercisePerMuscleAndMaxCount() {
        for _ in 0..<20 {
            let result = SessionGenerator.generate(from: ExerciseLibrary.all, mode: .gym, hasDumbbells: true,
                                                   history: [], maxExercises: 5)
            XCTAssertLessThanOrEqual(result.count, 5)
            XCTAssertEqual(Set(result.map { $0.muscle }).count, result.count)
        }
    }

    func testGeneratorPrefersNativeExercisesInGym() {
        let result = SessionGenerator.generate(from: ExerciseLibrary.all, mode: .gym, hasDumbbells: true,
                                               history: [], shuffle: false)
        XCTAssertEqual(result.first?.nativeMode, .gym)
    }

    func testLibrarySize() {
        XCTAssertEqual(ExerciseLibrary.home.count, 15)
        XCTAssertEqual(ExerciseLibrary.gym.count, 15)
        XCTAssertEqual(Set(ExerciseLibrary.all.map { $0.id }).count, 30, "exercise IDs must be unique")
        for exercise in ExerciseLibrary.home {
            XCTAssertTrue([Equipment.bodyweight, .dumbbells].contains(exercise.equipment))
        }
    }
}
