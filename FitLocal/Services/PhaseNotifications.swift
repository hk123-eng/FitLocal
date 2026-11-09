import Foundation
import UserNotifications

/// Local notifications (no server, no push entitlement) at each phase boundary,
/// so cues still arrive if the phone is locked mid-session.
/// They are only shown while the app is in the background.
enum PhaseNotifications {
    private static let idPrefix = "fitlocal.phase."
    private static let maxIDs = 64

    static func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    static func schedule(phases: [TimerPhase], fromElapsed elapsed: TimeInterval) {
        cancelAll()
        let center = UNUserNotificationCenter.current()
        for index in 1...max(1, phases.count) where index <= phases.count && index < maxIDs {
            let offset = PhaseMath.startOffset(ofPhase: index, in: phases) - elapsed
            guard offset >= 1 else { continue }
            let content = UNMutableNotificationContent()
            if index < phases.count {
                let phase = phases[index]
                content.title = phase.kind.label
                content.body = phase.label == phase.kind.label
                    ? "\(Format.duration(phase.duration))"
                    : "\(phase.label) · \(Format.duration(phase.duration))"
            } else {
                content.title = "Workout complete"
                content.body = "Open the app to see your summary."
            }
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: offset, repeats: false)
            let request = UNNotificationRequest(identifier: idPrefix + "\(index)", content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }

    static func cancelAll() {
        let ids = (0..<maxIDs).map { idPrefix + "\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
