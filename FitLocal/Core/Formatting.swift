import Foundation

enum Format {
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    /// Countdown display: rounds up so "0:00" only shows at the very end.
    static func countdown(_ seconds: TimeInterval) -> String {
        duration(max(0, seconds).rounded(.up))
    }

    static func kcal(_ value: Double) -> String {
        "\(Int(max(0, value).rounded())) kcal"
    }

    /// Every calorie number shown in the UI goes through this.
    static func kcalEstimate(_ value: Double) -> String {
        "≈ \(kcal(value)) (estimate)"
    }

    static func number(_ value: Double, maxFractionDigits: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(0...maxFractionDigits)))
    }

    static func weight(kg: Double, units: UnitSystem) -> String {
        "\(number(units.displayWeight(fromKg: kg))) \(units.weightSymbol)"
    }
}
