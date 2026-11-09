import Foundation
import Combine

/// Drives a running interval session. Time comes from TimerClock (absolute timestamps),
/// so after the screen locks the next tick jumps straight to the correct phase.
@MainActor
final class IntervalSessionModel: ObservableObject {
    let preset: IntervalPreset
    let phases: [TimerPhase]
    let workMET: Double
    let restMET: Double
    let notificationsEnabled: Bool

    @Published private(set) var snapshot: TimerSnapshot
    @Published private(set) var isRunning = false
    @Published private(set) var hasStarted = false
    private(set) var startDate: Date?

    private var clock = TimerClock()
    private var lastElapsed: TimeInterval = 0
    private let cues = CueService.shared

    init(preset: IntervalPreset, workMET: Double, restMET: Double, notificationsEnabled: Bool) {
        self.preset = preset
        let phases = preset.phases()
        self.phases = phases
        self.workMET = workMET
        self.restMET = restMET
        self.notificationsEnabled = notificationsEnabled
        self.snapshot = PhaseMath.snapshot(phases: phases, elapsed: 0)
    }

    var currentPhase: TimerPhase? {
        snapshot.phaseIndex < phases.count ? phases[snapshot.phaseIndex] : nil
    }

    var nextPhase: TimerPhase? {
        let next = snapshot.phaseIndex + 1
        return next < phases.count ? phases[next] : nil
    }

    var totalDuration: TimeInterval {
        phases.reduce(0) { $0 + $1.duration }
    }

    var workRounds: Int { preset.rounds }

    func start() {
        guard !hasStarted else { return }
        let now = Date()
        startDate = now
        hasStarted = true
        clock.start(at: now)
        isRunning = true
        cues.activateAudio()
        if let phase = currentPhase { cues.phaseStarted(phase) }
        scheduleNotifications()
    }

    func pause() {
        guard isRunning else { return }
        clock.pause(at: Date())
        isRunning = false
        PhaseNotifications.cancelAll()
        tick()
    }

    func resume() {
        guard hasStarted, !isRunning, !snapshot.isFinished else { return }
        clock.start(at: Date())
        isRunning = true
        scheduleNotifications()
    }

    func skipPhase() {
        guard hasStarted, !snapshot.isFinished else { return }
        let target = PhaseMath.startOffset(ofPhase: snapshot.phaseIndex + 1, in: phases)
        clock.jump(to: target, at: Date())
        tick()
        if isRunning { scheduleNotifications() }
    }

    /// Called several times a second by the view, and whenever the app becomes active.
    func tick() {
        guard hasStarted else { return }
        let now = Date()
        let elapsed = clock.elapsed(at: now)
        let events = PhaseMath.cues(phases: phases, from: lastElapsed, to: elapsed)
        lastElapsed = elapsed
        snapshot = PhaseMath.snapshot(phases: phases, elapsed: elapsed)
        for event in events {
            switch event {
            case .phaseStarted(let index): cues.phaseStarted(phases[index])
            case .countdown(let seconds): cues.countdown(seconds)
            case .finished: cues.finished()
            }
        }
        if snapshot.isFinished && isRunning {
            clock.pause(at: now)
            isRunning = false
            PhaseNotifications.cancelAll()
        }
    }

    /// Stop the session (finished or ended early).
    func stop() {
        if isRunning {
            clock.pause(at: Date())
            isRunning = false
        }
        tick()
        PhaseNotifications.cancelAll()
        cues.deactivateAudio()
    }

    func metKcal(weightKg: Double) -> Double {
        PhaseMath.metKcal(phases: phases, elapsed: snapshot.totalElapsed,
                          workMET: workMET, restMET: restMET,
                          warmUpMET: preset.warmUpMET, coolDownMET: preset.coolDownMET,
                          weightKg: weightKg)
    }

    /// Builds the record to store. Uses the heart-rate method only when HR data qualifies.
    func makeRecord(profile: BodyProfile, mode: TrainingMode, averageHeartRate: Double?) -> WorkoutRecord {
        let end = Date()
        let start = startDate ?? end
        let elapsed = snapshot.totalElapsed
        let times = PhaseMath.timeByKind(phases: phases, elapsed: elapsed)
        let estimate = CalorieCalculator.estimate(metKcal: metKcal(weightKg: profile.weightKg),
                                                  minutes: elapsed / 60,
                                                  averageHeartRate: averageHeartRate,
                                                  profile: profile, isStrength: false)
        let record = WorkoutRecord(kind: .interval, title: preset.name, mode: mode, startDate: start, endDate: end)
        record.activeSeconds = elapsed
        record.workSeconds = times[.work] ?? 0
        record.restSeconds = times[.rest] ?? 0
        record.estimatedKcal = estimate.kcal
        record.calorieMethodRaw = estimate.method.rawValue
        record.averageHeartRate = averageHeartRate
        return record
    }

    private func scheduleNotifications() {
        guard notificationsEnabled else { return }
        PhaseNotifications.schedule(phases: phases, fromElapsed: clock.elapsed(at: Date()))
    }
}
