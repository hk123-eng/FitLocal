import Foundation
import HealthKit

enum HealthKitError: LocalizedError {
    case unavailable
    case notConfigured
    case denied
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Apple Health isn't available on this device."
        case .notConfigured:
            return "HealthKit isn't set up in this build. Add the HealthKit capability and the two Health usage descriptions in Xcode (see SETUP.md)."
        case .denied:
            return "Permission to save workouts was denied. You can change this in Settings › Health › Data Access & Devices › FitLocal."
        case .failed(let message):
            return "Saving to Apple Health failed: \(message)"
        }
    }
}

/// Optional Apple Health integration. The app works fully without it.
@MainActor
final class HealthKitService {
    static let shared = HealthKitService()

    private let store = HKHealthStore()

    private init() {}

    var isHealthDataAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Requesting authorization without these Info.plist keys crashes the app, so check first.
    var hasUsageDescriptions: Bool {
        Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil
            && Bundle.main.object(forInfoDictionaryKey: "NSHealthUpdateUsageDescription") != nil
    }

    private var energyType: HKQuantityType {
        HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
    }

    private var heartRateType: HKQuantityType {
        HKQuantityType.quantityType(forIdentifier: .heartRate)!
    }

    func requestAuthorization() async throws {
        guard isHealthDataAvailable else { throw HealthKitError.unavailable }
        guard hasUsageDescriptions else { throw HealthKitError.notConfigured }
        let share: Set<HKSampleType> = [HKObjectType.workoutType(), energyType]
        let read: Set<HKObjectType> = [heartRateType]
        do {
            try await store.requestAuthorization(toShare: share, read: read)
        } catch {
            throw HealthKitError.failed(error.localizedDescription)
        }
    }

    /// Human-readable write-permission status for the Profile screen.
    var writeStatusText: String {
        guard isHealthDataAvailable else { return "Not available on this device" }
        guard hasUsageDescriptions else { return "Not configured in this build" }
        switch store.authorizationStatus(for: HKObjectType.workoutType()) {
        case .sharingAuthorized: return "Allowed"
        case .sharingDenied: return "Denied (change in the Health app)"
        default: return "Not yet asked"
        }
    }

    /// Saves a workout and associates an active-energy sample with it via HKWorkoutBuilder.
    func saveWorkout(kind: SessionKind, start: Date, end: Date, kcal: Double) async throws {
        try await requestAuthorization()
        guard store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
            throw HealthKitError.denied
        }
        let includeEnergy = kcal > 0 && store.authorizationStatus(for: energyType) == .sharingAuthorized
        do {
            try await Self.buildWorkout(store: store,
                                        activityType: kind == .strength ? .traditionalStrengthTraining : .highIntensityIntervalTraining,
                                        start: start, end: end,
                                        kcal: includeEnergy ? kcal : 0)
        } catch {
            throw HealthKitError.failed(error.localizedDescription)
        }
    }

    /// HKWorkoutBuilder pipeline: begin → add active-energy sample → end → finish.
    /// Samples added through the builder are associated with the saved workout.
    nonisolated private static func buildWorkout(store: HKHealthStore, activityType: HKWorkoutActivityType,
                                                 start: Date, end: Date, kcal: Double) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.beginCollection(withStart: start) { success, error in
                Self.resume(continuation, success: success, error: error)
            }
        }
        if kcal > 0, let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            let quantity = HKQuantity(unit: .kilocalorie(), doubleValue: kcal)
            let sample = HKQuantitySample(type: energyType, quantity: quantity, start: start, end: end)
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                builder.add([sample]) { success, error in
                    Self.resume(continuation, success: success, error: error)
                }
            }
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.endCollection(withEnd: end) { success, error in
                Self.resume(continuation, success: success, error: error)
            }
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.finishWorkout { workout, error in
                Self.resume(continuation, success: workout != nil, error: error)
            }
        }
    }

    nonisolated private static func resume(_ continuation: CheckedContinuation<Void, Error>, success: Bool, error: Error?) {
        if let error {
            continuation.resume(throwing: error)
        } else if !success {
            continuation.resume(throwing: NSError(domain: "FitLocal.HealthKit", code: 1,
                                                  userInfo: [NSLocalizedDescriptionKey: "HealthKit reported failure."]))
        } else {
            continuation.resume()
        }
    }

    /// Average heart rate already stored in Health for the time window (e.g. written by an
    /// Apple Watch). An iPhone alone does not measure heart rate, so this is usually nil.
    func averageHeartRate(from start: Date, to end: Date) async -> Double? {
        guard isHealthDataAvailable, hasUsageDescriptions, end > start else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: heartRateType, predicate: predicate),
            options: .discreteAverage)
        guard let statistics = try? await descriptor.result(for: store) else { return nil }
        let unit = HKUnit.count().unitDivided(by: HKUnit.minute())
        return statistics.averageQuantity()?.doubleValue(for: unit)
    }
}
