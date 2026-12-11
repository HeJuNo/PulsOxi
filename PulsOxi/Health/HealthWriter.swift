import Foundation
import HealthKit
import PulsOxiKit

@MainActor
final class HealthWriter {
    private let store = HKHealthStore()

    private var sampleTypes: Set<HKSampleType> {
        [HKQuantityType(.oxygenSaturation), HKQuantityType(.heartRate)]
    }

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try? await store.requestAuthorization(toShare: sampleTypes, read: [])
    }

    func write(_ summary: MinuteSummary) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let spo2 = HKQuantitySample(
            type: HKQuantityType(.oxygenSaturation),
            quantity: HKQuantity(unit: .percent(), doubleValue: summary.healthSpo2Fraction),
            start: summary.minuteStart,
            end: summary.minuteStart)
        let heartRate = HKQuantitySample(
            type: HKQuantityType(.heartRate),
            quantity: HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()),
                                doubleValue: summary.pulse),
            start: summary.minuteStart,
            end: summary.minuteStart)
        try await store.save([spo2, heartRate])
    }
}
