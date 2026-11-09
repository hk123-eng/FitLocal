import XCTest
@testable import FitLocal

@MainActor
final class TimerTests: XCTestCase {
    // Tabata: warm-up 300, 8 x (20 work / 10 rest, no rest after last), cool-down 180

    func testTabataStructure() {
        let phases = IntervalPreset.tabata.phases()
        XCTAssertEqual(phases.count, 1 + 8 + 7 + 1)
        XCTAssertEqual(phases.first?.kind, .warmUp)
        XCTAssertEqual(phases.last?.kind, .coolDown)
        XCTAssertEqual(phases.filter { $0.kind == .work }.count, 8)
        XCTAssertTrue(phases.filter { $0.kind == .work }.allSatisfy { $0.duration == 20 })
        XCTAssertTrue(phases.filter { $0.kind == .rest }.allSatisfy { $0.duration == 10 })
        XCTAssertEqual(IntervalPreset.tabata.totalDuration, 300 + 160 + 70 + 180)
        XCTAssertEqual(phases.map { $0.id }, Array(0..<phases.count))
    }

    func testNorwegian4x4Structure() {
        let phases = IntervalPreset.norwegian4x4.phases()
        let work = phases.filter { $0.kind == .work }
        let rest = phases.filter { $0.kind == .rest }
        XCTAssertEqual(work.count, 4)
        XCTAssertTrue(work.allSatisfy { $0.duration == 240 })
        XCTAssertEqual(rest.count, 3)
        XCTAssertTrue(rest.allSatisfy { $0.duration == 180 })
        XCTAssertEqual(IntervalPreset.norwegian4x4.totalDuration, 600 + 960 + 540 + 300)
    }

    func testAllPresetsHaveWarmUpAndCoolDown() {
        XCTAssertEqual(IntervalPreset.all.count, 6)
        for preset in IntervalPreset.all {
            let phases = preset.phases()
            XCTAssertEqual(phases.first?.kind, .warmUp, preset.name)
            XCTAssertEqual(phases.last?.kind, .coolDown, preset.name)
            XCTAssertEqual(phases.filter { $0.kind == .work }.count, preset.rounds, preset.name)
        }
        XCTAssertEqual(IntervalPreset.thirtyThirty.work, 30)
        XCTAssertEqual(IntervalPreset.thirtyThirty.rest, 30)
        XCTAssertEqual(IntervalPreset.fortyTwenty.work, 40)
        XCTAssertEqual(IntervalPreset.fortyTwenty.rest, 20)
        XCTAssertEqual(IntervalPreset.beginnerRamp.work, 10)
        XCTAssertEqual(IntervalPreset.beginnerRamp.rest, 20)
        XCTAssertEqual(IntervalPreset.homeCircuit.work, 40)
        XCTAssertEqual(IntervalPreset.homeCircuit.rest, 20)
    }

    func testCircuitLabelsCycle() {
        let work = IntervalPreset.homeCircuit.phases().filter { $0.kind == .work }
        XCTAssertEqual(work[0].label, "Squats")
        XCTAssertEqual(work[5].label, "Jumping jacks")
        XCTAssertEqual(work[6].label, "Squats")
    }

    func testSnapshotPositions() {
        let phases = IntervalPreset.tabata.phases()

        let start = PhaseMath.snapshot(phases: phases, elapsed: 0)
        XCTAssertEqual(start.phaseIndex, 0)
        XCTAssertEqual(start.phaseRemaining, 300, accuracy: 1e-9)

        let firstWork = PhaseMath.snapshot(phases: phases, elapsed: 300)
        XCTAssertEqual(firstWork.phaseIndex, 1)
        XCTAssertEqual(phases[firstWork.phaseIndex].kind, .work)
        XCTAssertEqual(firstWork.phaseRemaining, 20, accuracy: 1e-9)

        let midWork = PhaseMath.snapshot(phases: phases, elapsed: 315)
        XCTAssertEqual(midWork.phaseIndex, 1)
        XCTAssertEqual(midWork.phaseElapsed, 15, accuracy: 1e-9)
        XCTAssertEqual(midWork.phaseRemaining, 5, accuracy: 1e-9)

        let firstRest = PhaseMath.snapshot(phases: phases, elapsed: 320)
        XCTAssertEqual(phases[firstRest.phaseIndex].kind, .rest)

        let done = PhaseMath.snapshot(phases: phases, elapsed: 710)
        XCTAssertTrue(done.isFinished)
        XCTAssertEqual(done.phaseIndex, phases.count)
        XCTAssertEqual(done.totalElapsed, 710, accuracy: 1e-9)

        let past = PhaseMath.snapshot(phases: phases, elapsed: 5000)
        XCTAssertTrue(past.isFinished)
        XCTAssertEqual(past.totalElapsed, 710, accuracy: 1e-9)

        let negative = PhaseMath.snapshot(phases: phases, elapsed: -5)
        XCTAssertEqual(negative.phaseIndex, 0)
    }

    func testStartOffset() {
        let phases = IntervalPreset.tabata.phases()
        XCTAssertEqual(PhaseMath.startOffset(ofPhase: 0, in: phases), 0)
        XCTAssertEqual(PhaseMath.startOffset(ofPhase: 1, in: phases), 300)
        XCTAssertEqual(PhaseMath.startOffset(ofPhase: 3, in: phases), 330)
        XCTAssertEqual(PhaseMath.startOffset(ofPhase: phases.count, in: phases), 710)
        XCTAssertEqual(PhaseMath.startOffset(ofPhase: 999, in: phases), 710)
    }

    func testTimeByKind() {
        let phases = IntervalPreset.tabata.phases()
        let partial = PhaseMath.timeByKind(phases: phases, elapsed: 310)
        XCTAssertEqual(partial[.warmUp] ?? 0, 300, accuracy: 1e-9)
        XCTAssertEqual(partial[.work] ?? 0, 10, accuracy: 1e-9)
        XCTAssertEqual(partial[.rest] ?? 0, 0, accuracy: 1e-9)

        let full = PhaseMath.timeByKind(phases: phases, elapsed: 710)
        XCTAssertEqual(full[.work] ?? 0, 160, accuracy: 1e-9)
        XCTAssertEqual(full[.rest] ?? 0, 70, accuracy: 1e-9)
        XCTAssertEqual(full[.coolDown] ?? 0, 180, accuracy: 1e-9)
    }

    func testCues() {
        let phases = IntervalPreset.tabata.phases()
        XCTAssertEqual(PhaseMath.cues(phases: phases, from: 299, to: 300.5), [.phaseStarted(1)])
        // Work phase 1 ends at 320: remaining 3.5 -> 2.8 crosses 3
        XCTAssertEqual(PhaseMath.cues(phases: phases, from: 316.5, to: 317.2), [.countdown(3)])
        // Remaining 4 -> 0.5 crosses 3, 2 and 1: only the latest is reported
        XCTAssertEqual(PhaseMath.cues(phases: phases, from: 316, to: 319.5), [.countdown(1)])
        XCTAssertEqual(PhaseMath.cues(phases: phases, from: 310, to: 311), [])
        XCTAssertEqual(PhaseMath.cues(phases: phases, from: 709, to: 711), [.finished])
        XCTAssertEqual(PhaseMath.cues(phases: phases, from: 400, to: 400), [])
    }

    func testCuesAfterLongGapJumpToCurrentPhase() {
        // Simulates the screen being locked from 0 s to 400 s.
        let phases = IntervalPreset.tabata.phases()
        let cues = PhaseMath.cues(phases: phases, from: 0, to: 400)
        let expected = PhaseMath.snapshot(phases: phases, elapsed: 400).phaseIndex
        XCTAssertEqual(expected, 7) // work 4: 390-410 s
        XCTAssertEqual(cues, [.phaseStarted(7)])
    }

    func testClockUsesAbsoluteTimestamps() {
        let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)
        var clock = TimerClock()
        XCTAssertEqual(clock.elapsed(at: t0), 0)

        clock.start(at: t0)
        XCTAssertTrue(clock.isRunning)
        // No ticks needed: an hour later the elapsed time is still correct.
        XCTAssertEqual(clock.elapsed(at: t0.addingTimeInterval(3600)), 3600, accuracy: 1e-9)

        var paused = TimerClock()
        paused.start(at: t0)
        paused.pause(at: t0.addingTimeInterval(10))
        XCTAssertFalse(paused.isRunning)
        XCTAssertEqual(paused.elapsed(at: t0.addingTimeInterval(100)), 10, accuracy: 1e-9)

        paused.start(at: t0.addingTimeInterval(100))
        XCTAssertEqual(paused.elapsed(at: t0.addingTimeInterval(105)), 15, accuracy: 1e-9)

        paused.jump(to: 50, at: t0.addingTimeInterval(105))
        XCTAssertEqual(paused.elapsed(at: t0.addingTimeInterval(106)), 51, accuracy: 1e-9)

        // Starting twice doesn't reset the running segment.
        paused.start(at: t0.addingTimeInterval(200))
        XCTAssertEqual(paused.elapsed(at: t0.addingTimeInterval(106)), 51, accuracy: 1e-9)
    }

    func testIntervalCaloriesUseWorkRestWarmCoolMETs() {
        let preset = IntervalPreset.tabata
        let kcal = PhaseMath.metKcal(phases: preset.phases(), elapsed: preset.totalDuration,
                                     workMET: 8, restMET: 2.5, warmUpMET: 4.3, coolDownMET: 2.5,
                                     weightKg: 70)
        // warm 4.3*1.225*5 + work 8*1.225*(160/60) + rest 2.5*1.225*(70/60) + cool 2.5*1.225*3
        let perMET: Double = 3.5 * 70 / 200 // 1.225 kcal per MET-minute at 70 kg
        let warm: Double = 4.3 * perMET * 5
        let work: Double = 8 * perMET * (160.0 / 60)
        let rest: Double = 2.5 * perMET * (70.0 / 60)
        let cool: Double = 2.5 * perMET * 3
        let expected = warm + work + rest + cool
        XCTAssertEqual(kcal, expected, accuracy: 1e-9)
        XCTAssertEqual(kcal, 65.23, accuracy: 0.01)
    }
}
