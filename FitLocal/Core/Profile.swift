import Foundation

enum Sex: String, Codable, CaseIterable, Identifiable {
    case male, female
    var id: String { rawValue }
    var label: String { self == .male ? "Male" : "Female" }
}

enum UnitSystem: String, Codable, CaseIterable, Identifiable {
    case metric, imperial
    var id: String { rawValue }
    var label: String { self == .metric ? "kg" : "lb" }
    var weightSymbol: String { label }

    static let poundsPerKilogram = 2.2046226218

    func displayWeight(fromKg kg: Double) -> Double {
        self == .metric ? kg : kg * Self.poundsPerKilogram
    }

    func kilograms(fromDisplay value: Double) -> Double {
        self == .metric ? value : value / Self.poundsPerKilogram
    }
}

struct BodyProfile: Equatable {
    var weightKg: Double
    var age: Int
    var sex: Sex
}

struct AppSettings: Codable, Equatable {
    var weightKg: Double = 70
    var age: Int = 30
    var sex: Sex = .male
    var units: UnitSystem = .metric
    var acceptedDisclaimer: Bool = false
    var hasCompletedProfile: Bool = false
    var mode: TrainingMode = .home
    var hasDumbbells: Bool = true
    var healthKitEnabled: Bool = false
    /// Editable MET used for passive rest between HIIT work intervals.
    var restMET: Double = METReference.defaultRest
    var phaseNotifications: Bool = true
    var voiceCues: Bool = true
    var hapticCues: Bool = true
}
