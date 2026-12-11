import Foundation
import Observation
import SwiftData
import PulsOxiKit

@MainActor
@Observable
final class OxiSession {
    private(set) var live: OxiReading?
    private(set) var simulationStarted = false
    private(set) var state: OxiConnectionState = .idle
    private(set) var devices: [OxiDevice] = []

    private let context: ModelContext
    private let health = HealthWriter()
    private let bluetooth = OxiBluetooth()
    private var aggregator = MinuteAggregator()
    private var syncingMinutes: Set<Date> = []
    private var autoConnectAttempted = false
#if DEBUG
    private var simulationTask: Task<Void, Never>?
#endif

    init(container: ModelContainer) {
        context = container.mainContext
        bluetooth.onStateChange = { [weak self] state in
            guard let self, !self.simulationStarted else { return }
            self.state = state
            if case .connected = state {
                Task { await self.health.requestAuthorization() }
            }
        }
        bluetooth.onDevicesChange = { [weak self] devices in
            self?.devices = devices
        }
        bluetooth.onReading = { [weak self] measurement in
            guard let self else { return }
            self.receive(OxiReading(spo2: measurement.spo2, pulse: measurement.pulse,
                                    perfusionIndex: measurement.perfusionIndex,
                                    timestamp: Date()))
        }
        bluetooth.onDisconnect = { [weak self] in self?.finishMinute() }
    }

    func startScan() { bluetooth.startScan() }

    func stopScan() { bluetooth.stopScan() }

    func autoConnect() {
        guard !autoConnectAttempted else { return }
        autoConnectAttempted = true
        bluetooth.startAutoConnect()
    }

    func connect(_ device: OxiDevice) { bluetooth.connect(device) }

    func disconnect() {
        finishMinute()
#if DEBUG
        if simulationStarted {
            simulationTask?.cancel()
            simulationTask = nil
            simulationStarted = false
            state = .idle
            return
        }
#endif
        bluetooth.disconnect()
    }

    func receive(_ reading: OxiReading) {
        live = reading
        context.insert(Reading(timestamp: reading.timestamp, spo2: reading.spo2,
                               pulse: reading.pulse, perfusionIndex: reading.perfusionIndex))
        if let summary = aggregator.add(reading) {
            persist(summary)
        }
    }

    func finishMinute() {
        if let summary = aggregator.finish() { persist(summary) }
    }

    func syncPending() async {
        let descriptor = FetchDescriptor<MinuteAverage>(predicate: #Predicate { !$0.healthSynced })
        guard let pending = try? context.fetch(descriptor) else { return }
        for average in pending { await sync(average) }
    }

#if DEBUG
    func startSimulation() {
        guard !simulationStarted else { return }
        simulationStarted = true
        state = .connected("Simulation")
        Task { await health.requestAuthorization() }
        simulationTask = Task {
            var timestamp = Date()
            while !Task.isCancelled {
                timestamp = timestamp.addingTimeInterval(5)
                receive(OxiReading(spo2: 97, pulse: 72, perfusionIndex: 1.2, timestamp: timestamp))
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
#endif

    private func persist(_ summary: MinuteSummary) {
        let start = summary.minuteStart
        let descriptor = FetchDescriptor<MinuteAverage>(predicate: #Predicate { $0.minuteStart == start })
        if let existing = try? context.fetch(descriptor).first {
            if !existing.healthSynced { Task { await sync(existing) } }
            return
        }
        let average = MinuteAverage(minuteStart: start, spo2: summary.spo2,
                                    pulse: summary.pulse, sampleCount: summary.sampleCount)
        context.insert(average)
        try? context.save()
        Task { await sync(average) }
    }

    private func sync(_ average: MinuteAverage) async {
        guard !average.healthSynced, !syncingMinutes.contains(average.minuteStart) else { return }
        syncingMinutes.insert(average.minuteStart)
        defer { syncingMinutes.remove(average.minuteStart) }
        let summary = MinuteSummary(minuteStart: average.minuteStart, spo2: average.spo2,
                                    pulse: average.pulse, sampleCount: average.sampleCount)
        do {
            try await health.write(summary)
            average.healthSynced = true
            try? context.save()
        } catch {
            // shortcut: write failures stay unsynced and are retried on next launch
        }
    }
}
