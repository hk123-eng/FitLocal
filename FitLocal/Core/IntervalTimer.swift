import Foundation

enum PhaseKind: String, Codable, CaseIterable {
    case warmUp, work, rest, coolDown
    var label: String {
        switch self {
        case .warmUp: return "Warm-up"
        case .work: return "Work"
        case .rest: return "Rest"
        case .coolDown: return "Cool-down"
        }
    }
}

struct TimerPhase: Equatable, Identifiable {
    let id: Int
    let kind: PhaseKind
    let duration: TimeInterval
    /// 1-based round for work/rest phases, 0 for warm-up and cool-down.
    let round: Int
    let label: String
}

/// An interval preset, defined as data.
struct IntervalPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let summary: String
    let symbol: String
    let warmUp: TimeInterval
    let work: TimeInterval
    let rest: TimeInterval
    let rounds: Int
    let coolDown: TimeInterval
    let workMET: Double
    /// nil = use the editable rest MET from Profile.
    let restMET: Double?
    let warmUpMET: Double
    let coolDownMET: Double
    /// Labels cycled through for work phases (e.g. circuit stations). Empty = "Work".
    let workLabels: [String]
    let restLabel: String
    let note: String?

    /// Warm-up, then work/rest rounds (no rest after the final work round), then cool-down.
    func phases() -> [TimerPhase] {
        var result: [TimerPhase] = []
        func add(_ kind: PhaseKind, _ duration: TimeInterval, _ round: Int, _ label: String) {
            guard duration > 0 else { return }
            result.append(TimerPhase(id: result.count, kind: kind, duration: duration, round: round, label: label))
        }
        add(.warmUp, warmUp, 0, "Warm-up")
        if rounds > 0 {
            for round in 1...rounds {
                let label = workLabels.isEmpty ? "Work" : workLabels[(round - 1) % workLabels.count]
                add(.work, work, round, label)
                if round < rounds {
                    add(.rest, rest, round, restLabel)
                }
            }
        }
        add(.coolDown, coolDown, 0, "Cool-down")
        return result
    }

    var totalDuration: TimeInterval {
        phases().reduce(0) { $0 + $1.duration }
    }
}

extension IntervalPreset {
    static let tabata = IntervalPreset(
        id: "tabata", name: "Tabata", summary: "8 × 20 s work / 10 s rest",
        symbol: "bolt.heart", warmUp: 300, work: 20, rest: 10, rounds: 8, coolDown: 180,
        workMET: METReference.circuitVigorous, restMET: nil,
        warmUpMET: METReference.briskWalk, coolDownMET: METReference.hathaYoga,
        workLabels: [], restLabel: "Rest",
        note: "Very hard, near-maximal effort in every work interval.")

    static let norwegian4x4 = IntervalPreset(
        id: "norwegian4x4", name: "Norwegian 4×4", summary: "4 × 4 min hard / 3 min active recovery",
        symbol: "heart.circle", warmUp: 600, work: 240, rest: 180, rounds: 4, coolDown: 300,
        workMET: METReference.running6mph, restMET: METReference.briskWalk,
        warmUpMET: METReference.briskWalk, coolDownMET: METReference.briskWalk,
        workLabels: [], restLabel: "Active recovery",
        note: "Work intervals target 90–95% of max heart rate. Keep moving easily during recovery. Works on a treadmill, bike, rower or uphill walk/run.")

    static let thirtyThirty = IntervalPreset(
        id: "30-30", name: "30/30", summary: "10 × 30 s work / 30 s rest",
        symbol: "timer", warmUp: 300, work: 30, rest: 30, rounds: 10, coolDown: 180,
        workMET: METReference.circuitVigorous, restMET: nil,
        warmUpMET: METReference.briskWalk, coolDownMET: METReference.hathaYoga,
        workLabels: [], restLabel: "Rest", note: nil)

    static let fortyTwenty = IntervalPreset(
        id: "40-20", name: "40/20", summary: "8 × 40 s work / 20 s rest",
        symbol: "stopwatch", warmUp: 300, work: 40, rest: 20, rounds: 8, coolDown: 180,
        workMET: METReference.circuitVigorous, restMET: nil,
        warmUpMET: METReference.briskWalk, coolDownMET: METReference.hathaYoga,
        workLabels: [], restLabel: "Rest", note: nil)

    static let beginnerRamp = IntervalPreset(
        id: "beginner", name: "Beginner ramp", summary: "10 × 10 s work / 20 s rest",
        symbol: "figure.walk.motion", warmUp: 300, work: 10, rest: 20, rounds: 10, coolDown: 180,
        workMET: METReference.circuitVigorous, restMET: nil,
        warmUpMET: METReference.briskWalk, coolDownMET: METReference.hathaYoga,
        workLabels: [], restLabel: "Rest",
        note: "Short efforts with long rests. Work at a pace you can control; build up over several weeks.")

    static let homeCircuit = IntervalPreset(
        id: "homeCircuit", name: "Home bodyweight circuit", summary: "12 × 40 s on / 20 s off, 6 stations",
        symbol: "figure.highintensity.intervaltraining", warmUp: 300, work: 40, rest: 20, rounds: 12, coolDown: 180,
        workMET: METReference.circuitVigorous, restMET: nil,
        warmUpMET: METReference.briskWalk, coolDownMET: METReference.hathaYoga,
        workLabels: ["Squats", "Push-ups", "Mountain climbers", "Reverse lunges", "Plank", "Jumping jacks"],
        restLabel: "Rest", note: "Two laps of six stations. No equipment needed.")

    static let all: [IntervalPreset] = [tabata, norwegian4x4, thirtyThirty, fortyTwenty, beginnerRamp, homeCircuit]
}

struct TimerSnapshot: Equatable {
    /// Equals phases.count when finished.
    let phaseIndex: Int
    let phaseElapsed: TimeInterval
    let phaseRemaining: TimeInterval
    let totalElapsed: TimeInterval
    let isFinished: Bool
}

enum TimerCue: Equatable {
    case phaseStarted(Int)
    case countdown(Int)
    case finished
}

/// Pure phase logic. Everything is derived from total elapsed time, which comes from
/// absolute timestamps (TimerClock), so the state is correct after the screen locks.
enum PhaseMath {
    static let countdownSeconds = [3, 2, 1]

    static func snapshot(phases: [TimerPhase], elapsed: TimeInterval) -> TimerSnapshot {
        let e = max(0, elapsed)
        var start: TimeInterval = 0
        for (index, phase) in phases.enumerated() {
            let end = start + phase.duration
            if e < end {
                return TimerSnapshot(phaseIndex: index, phaseElapsed: e - start,
                                     phaseRemaining: end - e, totalElapsed: e, isFinished: false)
            }
            start = end
        }
        return TimerSnapshot(phaseIndex: phases.count, phaseElapsed: 0, phaseRemaining: 0,
                             totalElapsed: start, isFinished: true)
    }

    static func startOffset(ofPhase index: Int, in phases: [TimerPhase]) -> TimeInterval {
        let clamped = max(0, min(index, phases.count))
        return phases.prefix(clamped).reduce(0) { $0 + $1.duration }
    }

    /// Seconds spent in each phase kind up to `elapsed`.
    static func timeByKind(phases: [TimerPhase], elapsed: TimeInterval) -> [PhaseKind: TimeInterval] {
        var out: [PhaseKind: TimeInterval] = [:]
        var start: TimeInterval = 0
        for phase in phases {
            let done = min(max(elapsed - start, 0), phase.duration)
            if done > 0 { out[phase.kind, default: 0] += done }
            start += phase.duration
        }
        return out
    }

    /// Cues to play when time advances from `old` to `new` elapsed seconds.
    /// After a long gap (e.g. screen locked) only the latest phase change is reported.
    static func cues(phases: [TimerPhase], from old: TimeInterval, to new: TimeInterval) -> [TimerCue] {
        guard new > old else { return [] }
        let before = snapshot(phases: phases, elapsed: old)
        let after = snapshot(phases: phases, elapsed: new)
        if after.phaseIndex != before.phaseIndex {
            return after.isFinished ? [.finished] : [.phaseStarted(after.phaseIndex)]
        }
        guard !after.isFinished else { return [] }
        let crossed = countdownSeconds.filter {
            before.phaseRemaining > Double($0) && after.phaseRemaining <= Double($0)
        }
        if let last = crossed.min() { return [.countdown(last)] }
        return []
    }

    /// MET-based kcal for the time completed so far.
    static func metKcal(phases: [TimerPhase], elapsed: TimeInterval, workMET: Double, restMET: Double,
                        warmUpMET: Double, coolDownMET: Double, weightKg: Double) -> Double {
        let times = timeByKind(phases: phases, elapsed: elapsed)
        func kcal(_ kind: PhaseKind, _ met: Double) -> Double {
            CalorieCalculator.metKcal(met: met, weightKg: weightKg, minutes: (times[kind] ?? 0) / 60)
        }
        return kcal(.warmUp, warmUpMET) + kcal(.work, workMET) + kcal(.rest, restMET) + kcal(.coolDown, coolDownMET)
    }
}

/// Wall-clock based stopwatch: elapsed = accumulated + (now - runningSince).
struct TimerClock: Equatable {
    private(set) var accumulated: TimeInterval = 0
    private(set) var runningSince: Date?

    init() {}

    var isRunning: Bool { runningSince != nil }

    func elapsed(at now: Date) -> TimeInterval {
        guard let since = runningSince else { return accumulated }
        return accumulated + max(0, now.timeIntervalSince(since))
    }

    mutating func start(at now: Date) {
        guard runningSince == nil else { return }
        runningSince = now
    }

    mutating func pause(at now: Date) {
        guard let since = runningSince else { return }
        accumulated += max(0, now.timeIntervalSince(since))
        runningSince = nil
    }

    /// Jump to an elapsed position (used for "skip phase").
    mutating func jump(to elapsed: TimeInterval, at now: Date) {
        accumulated = max(0, elapsed)
        if runningSince != nil { runningSince = now }
    }
}
