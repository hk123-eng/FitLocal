import Foundation

/// Reference MET values (Compendium of Physical Activities), as specified for this app.
enum METReference {
    static let circuitVigorous = 8.0
    static let kettlebellVigorous = 8.0
    static let jumpRope = 12.3
    static let running6mph = 9.8
    static let briskWalk = 4.3
    static let resistanceTraining = 3.5
    static let explosiveSquats = 5.0
    static let hathaYoga = 2.5
    /// App default for passive rest between HIIT work intervals (editable in Profile).
    /// This is a chosen light-activity value, not a Compendium entry for "rest".
    static let defaultRest = 2.5
}

enum CalorieMethod: String, Codable {
    case met, heartRate
    var label: String {
        self == .met ? "MET method" : "Heart-rate method (Keytel 2005)"
    }
}

struct CalorieEstimate: Equatable {
    var kcal: Double
    var method: CalorieMethod
}

enum CalorieCalculator {
    /// Below this fraction of max HR the Keytel equation is not used.
    static let keytelMinimumFractionOfMaxHR = 0.57

    /// kcal = MET x 3.5 x weightKg / 200 x minutes
    static func metKcal(met: Double, weightKg: Double, minutes: Double) -> Double {
        guard met > 0, weightKg > 0, minutes > 0 else { return 0 }
        return met * 3.5 * weightKg / 200.0 * minutes
    }

    /// HIIT: work MET for work time, a lower MET for rest time.
    static func intervalKcal(workMET: Double, workMinutes: Double,
                             restMET: Double, restMinutes: Double,
                             weightKg: Double) -> Double {
        metKcal(met: workMET, weightKg: weightKg, minutes: workMinutes)
            + metKcal(met: restMET, weightKg: weightKg, minutes: restMinutes)
    }

    /// Max HR = 208 - 0.7 x age (Tanaka).
    static func maxHeartRate(age: Int) -> Double {
        208.0 - 0.7 * Double(age)
    }

    /// Keytel et al. 2005, equation without VO2max. Result in kJ/min (may be negative).
    static func keytelKJPerMinute(heartRate: Double, weightKg: Double, age: Int, sex: Sex) -> Double {
        let a = Double(age)
        switch sex {
        case .male:
            return -55.0969 + 0.6309 * heartRate + 0.1988 * weightKg + 0.2017 * a
        case .female:
            return -20.4022 + 0.4472 * heartRate - 0.1263 * weightKg + 0.074 * a
        }
    }

    /// kcal/min = kJ/min / 4.184, clamped at 0.
    static func keytelKcalPerMinute(heartRate: Double, weightKg: Double, age: Int, sex: Sex) -> Double {
        max(0, keytelKJPerMinute(heartRate: heartRate, weightKg: weightKg, age: age, sex: sex) / 4.184)
    }

    /// Heart-rate method is only used for non-strength sessions with HR data at or above ~57% of max HR.
    static func canUseHeartRate(averageHeartRate: Double?, age: Int, isStrength: Bool) -> Bool {
        guard !isStrength, let hr = averageHeartRate, hr > 0 else { return false }
        return hr >= keytelMinimumFractionOfMaxHR * maxHeartRate(age: age)
    }

    /// Picks the heart-rate method when allowed, otherwise returns the MET estimate.
    static func estimate(metKcal: Double, minutes: Double, averageHeartRate: Double?,
                         profile: BodyProfile, isStrength: Bool) -> CalorieEstimate {
        if canUseHeartRate(averageHeartRate: averageHeartRate, age: profile.age, isStrength: isStrength),
           let hr = averageHeartRate, minutes > 0 {
            let perMinute = keytelKcalPerMinute(heartRate: hr, weightKg: profile.weightKg,
                                                age: profile.age, sex: profile.sex)
            return CalorieEstimate(kcal: perMinute * minutes, method: .heartRate)
        }
        return CalorieEstimate(kcal: max(0, metKcal), method: .met)
    }
}
