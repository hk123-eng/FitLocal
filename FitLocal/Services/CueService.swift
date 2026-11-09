import Foundation
import AVFoundation
import AudioToolbox
import UIKit

/// Haptic, beep and spoken cues for the interval timer. All on-device; no network.
@MainActor
final class CueService {
    static let shared = CueService()

    var voiceEnabled = true
    var hapticsEnabled = true

    private let synthesizer = AVSpeechSynthesizer()
    private let notification = UINotificationFeedbackGenerator()
    private let impact = UIImpactFeedbackGenerator(style: .medium)

    /// System sound ID for a short "tock"; system sounds follow the ring/silent switch.
    private let countdownSoundID: SystemSoundID = 1057

    private init() {}

    /// Playback category so spoken cues are audible with the silent switch on,
    /// mixed with (and ducking) any music that is playing.
    func activateAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
        try? session.setActive(true)
        notification.prepare()
        impact.prepare()
    }

    /// Lets other audio return to full volume. If speech is still playing (e.g. "Workout
    /// complete") the system may refuse; that's fine, the utterance finishes normally.
    func deactivateAudio() {
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    func phaseStarted(_ phase: TimerPhase) {
        if hapticsEnabled { notification.notificationOccurred(.success) }
        let text: String
        switch phase.kind {
        case .work: text = phase.label == "Work" ? "Go" : phase.label
        case .rest: text = phase.label
        case .warmUp: text = "Warm up"
        case .coolDown: text = "Cool down"
        }
        speak(text)
    }

    func countdown(_ secondsLeft: Int) {
        AudioServicesPlaySystemSound(countdownSoundID)
        if hapticsEnabled { impact.impactOccurred() }
    }

    func finished() {
        if hapticsEnabled { notification.notificationOccurred(.success) }
        speak("Workout complete")
    }

    private func speak(_ text: String) {
        guard voiceEnabled else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }
}
