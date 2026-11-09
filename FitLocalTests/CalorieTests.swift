import XCTest
@testable import FitLocal

@MainActor
final class CalorieTests: XCTestCase {
    func testMETFormula() {
        // 8 x 3.5 x 70 / 200 x 10 = 98
        XCTAssertEqual(CalorieCalculator.metKcal(met: 8, weightKg: 70, minutes: 10), 98, accuracy: 1e-9)
        // 3.5 x 3.5 x 80 / 200 x 60 = 294
        XCTAssertEqual(CalorieCalculator.metKcal(met: 3.5, weightKg: 80, minutes: 60), 294, accuracy: 1e-9)
    }

    func testMETFormulaRejectsNonPositiveInputs() {
        XCTAssertEqual(CalorieCalculator.metKcal(met: 0, weightKg: 70, minutes: 10), 0)
        XCTAssertEqual(CalorieCalculator.metKcal(met: 8, weightKg: 0, minutes: 10), 0)
        XCTAssertEqual(CalorieCalculator.metKcal(met: 8, weightKg: 70, minutes: -1), 0)
    }

    func testIntervalUsesSeparateWorkAndRestMET() {
        // work: 8 x 3.5 x 80 / 200 x 4 = 44.8; rest: 2.5 x 3.5 x 80 / 200 x 2 = 7.0
        let kcal = CalorieCalculator.intervalKcal(workMET: 8, workMinutes: 4, restMET: 2.5, restMinutes: 2, weightKg: 80)
        XCTAssertEqual(kcal, 51.8, accuracy: 1e-9)
    }

    func testMaxHeartRate() {
        XCTAssertEqual(CalorieCalculator.maxHeartRate(age: 30), 187, accuracy: 1e-9)
        XCTAssertEqual(CalorieCalculator.maxHeartRate(age: 50), 173, accuracy: 1e-9)
    }

    func testKeytelMale() {
        // -55.0969 + 0.6309*150 + 0.1988*80 + 0.2017*30 = 61.4931 kJ/min
        let kj = CalorieCalculator.keytelKJPerMinute(heartRate: 150, weightKg: 80, age: 30, sex: .male)
        XCTAssertEqual(kj, 61.4931, accuracy: 1e-9)
        let kcal = CalorieCalculator.keytelKcalPerMinute(heartRate: 150, weightKg: 80, age: 30, sex: .male)
        XCTAssertEqual(kcal, 61.4931 / 4.184, accuracy: 1e-9)
    }

    func testKeytelFemale() {
        // -20.4022 + 0.4472*140 - 0.1263*60 + 0.074*25 = 36.4778 kJ/min
        let kj = CalorieCalculator.keytelKJPerMinute(heartRate: 140, weightKg: 60, age: 25, sex: .female)
        XCTAssertEqual(kj, 36.4778, accuracy: 1e-9)
        let kcal = CalorieCalculator.keytelKcalPerMinute(heartRate: 140, weightKg: 60, age: 25, sex: .female)
        XCTAssertEqual(kcal, 36.4778 / 4.184, accuracy: 1e-9)
    }

    func testKeytelClampsAtZero() {
        // -55.0969 + 0.6309*40 + 0.1988*50 + 0.2017*20 < 0
        XCTAssertLessThan(CalorieCalculator.keytelKJPerMinute(heartRate: 40, weightKg: 50, age: 20, sex: .male), 0)
        XCTAssertEqual(CalorieCalculator.keytelKcalPerMinute(heartRate: 40, weightKg: 50, age: 20, sex: .male), 0)
    }

    func testHeartRateThreshold() {
        // age 30: max 187, 57% = 106.59 bpm
        XCTAssertFalse(CalorieCalculator.canUseHeartRate(averageHeartRate: 100, age: 30, isStrength: false))
        XCTAssertTrue(CalorieCalculator.canUseHeartRate(averageHeartRate: 110, age: 30, isStrength: false))
        XCTAssertFalse(CalorieCalculator.canUseHeartRate(averageHeartRate: nil, age: 30, isStrength: false))
        XCTAssertFalse(CalorieCalculator.canUseHeartRate(averageHeartRate: 0, age: 30, isStrength: false))
    }

    func testHeartRateMethodNeverUsedForStrength() {
        XCTAssertFalse(CalorieCalculator.canUseHeartRate(averageHeartRate: 160, age: 30, isStrength: true))
        let profile = BodyProfile(weightKg: 80, age: 30, sex: .male)
        let estimate = CalorieCalculator.estimate(metKcal: 120, minutes: 40, averageHeartRate: 160,
                                                  profile: profile, isStrength: true)
        XCTAssertEqual(estimate.method, .met)
        XCTAssertEqual(estimate.kcal, 120, accuracy: 1e-9)
    }

    func testEstimateFallsBackToMETBelowThreshold() {
        let profile = BodyProfile(weightKg: 80, age: 30, sex: .male)
        let estimate = CalorieCalculator.estimate(metKcal: 100, minutes: 20, averageHeartRate: 100,
                                                  profile: profile, isStrength: false)
        XCTAssertEqual(estimate.method, .met)
        XCTAssertEqual(estimate.kcal, 100, accuracy: 1e-9)
    }

    func testEstimateUsesHeartRateWhenAvailable() {
        let profile = BodyProfile(weightKg: 80, age: 30, sex: .male)
        let estimate = CalorieCalculator.estimate(metKcal: 100, minutes: 20, averageHeartRate: 150,
                                                  profile: profile, isStrength: false)
        XCTAssertEqual(estimate.method, .heartRate)
        XCTAssertEqual(estimate.kcal, 61.4931 / 4.184 * 20, accuracy: 1e-9)
    }
}
