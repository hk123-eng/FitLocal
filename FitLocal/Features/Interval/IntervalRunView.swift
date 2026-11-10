import SwiftUI
import SwiftData
import UIKit

@MainActor
struct IntervalRunView: View {
    let config: IntervalRunConfig

    @StateObject private var model: IntervalSessionModel
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var showEndConfirm = false
    @State private var finishedRecord: WorkoutRecord?
    @State private var isSaving = false

    private let ticker = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    init(config: IntervalRunConfig, notificationsEnabled: Bool) {
        self.config = config
        _model = StateObject(wrappedValue: IntervalSessionModel(preset: config.preset,
                                                                workMET: config.workMET,
                                                                restMET: config.restMET,
                                                                notificationsEnabled: notificationsEnabled))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let record = finishedRecord {
                    SessionSummaryView(record: record)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { dismiss() }
                            }
                        }
                } else if isSaving {
                    ProgressView("Saving…")
                } else {
                    runningContent
                }
            }
        }
        .onAppear {
            CueService.shared.voiceEnabled = settings.settings.voiceCues
            CueService.shared.hapticsEnabled = settings.settings.hapticCues
            UIApplication.shared.isIdleTimerDisabled = true
            model.start()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.stop()
        }
        .onReceive(ticker) { _ in
            guard finishedRecord == nil, !isSaving else { return }
            model.tick()
            if model.snapshot.isFinished { finish() }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active { model.tick() }
        }
    }

    // MARK: - Running UI

    private var runningContent: some View {
        VStack(spacing: 20) {
            Text(model.currentPhase?.kind.label.uppercased() ?? "DONE")
                .font(.headline)
                .foregroundStyle(phaseColor)
            // Station/recovery name; blank when it would just repeat the phase type
            // (a space keeps the layout from jumping between phases).
            Text(phaseSubtitle)
                .font(.title.bold())
                .multilineTextAlignment(.center)

            ZStack {
                Circle()
                    .stroke(lineWidth: 14)
                    .opacity(0.15)
                Circle()
                    .trim(from: 0, to: phaseProgress)
                    .stroke(style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 4) {
                    Text(Format.countdown(model.snapshot.phaseRemaining))
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                    Text(roundText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(phaseColor)
            .frame(width: 260, height: 260)

            if let next = model.nextPhase {
                Text("Next: \(next.label) · \(Format.duration(next.duration))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 32) {
                statBlock("Elapsed", Format.duration(model.snapshot.totalElapsed))
                statBlock("Left", Format.duration(model.totalDuration - model.snapshot.totalElapsed))
            }

            Text("Calories so far: \(Format.kcalEstimate(model.metKcal(weightKg: settings.settings.weightKg)))")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 40) {
                Button {
                    if model.isRunning { model.pause() } else { model.resume() }
                } label: {
                    Image(systemName: model.isRunning ? "pause.fill" : "play.fill")
                        .font(.title)
                        .frame(width: 72, height: 72)
                }
                .buttonStyle(.borderedProminent)
                .clipShape(Circle())
                .accessibilityLabel(model.isRunning ? "Pause" : "Resume")

                Button {
                    model.skipPhase()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.title2)
                        .frame(width: 60, height: 60)
                }
                .buttonStyle(.bordered)
                .clipShape(Circle())
                .accessibilityLabel("Skip phase")
            }
        }
        .padding()
        .navigationTitle(config.preset.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("End") { showEndConfirm = true }
            }
        }
        .confirmationDialog("End this session?", isPresented: $showEndConfirm, titleVisibility: .visible) {
            Button("End and save") { finish() }
            Button("Discard", role: .destructive) {
                model.stop()
                dismiss()
            }
            Button("Keep going", role: .cancel) {}
        }
    }

    private func statBlock(_ title: String, _ value: String) -> some View {
        VStack {
            Text(value).font(.title3.monospacedDigit())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var phaseProgress: Double {
        guard let phase = model.currentPhase, phase.duration > 0 else { return 1 }
        return min(1, max(0, model.snapshot.phaseElapsed / phase.duration))
    }

    private var phaseSubtitle: String {
        guard let phase = model.currentPhase,
              phase.label.caseInsensitiveCompare(phase.kind.label) != .orderedSame else { return " " }
        return phase.label
    }

    private var roundText: String {
        guard let phase = model.currentPhase else { return "" }
        switch phase.kind {
        case .work, .rest: return "Round \(phase.round) of \(model.workRounds)"
        case .warmUp, .coolDown: return phase.kind.label
        }
    }

    private var phaseColor: Color {
        guard let kind = model.currentPhase?.kind else { return .green }
        switch kind {
        case .work: return .orange
        case .rest: return .teal
        case .warmUp: return .yellow
        case .coolDown: return .blue
        }
    }

    // MARK: - Finish

    private func finish() {
        guard finishedRecord == nil, !isSaving else { return }
        isSaving = true
        model.stop()
        let profile = settings.profile
        let mode = settings.settings.mode
        let useHealth = settings.settings.healthKitEnabled
        let start = model.startDate ?? Date()
        let end = Date()
        Task { @MainActor in
            var heartRate: Double?
            if useHealth {
                heartRate = await HealthKitService.shared.averageHeartRate(from: start, to: end)
            }
            let record = model.makeRecord(profile: profile, mode: mode, averageHeartRate: heartRate)
            modelContext.insert(record)
            try? modelContext.save()
            finishedRecord = record
            isSaving = false
        }
    }
}
