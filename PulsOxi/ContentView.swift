import Foundation
import SwiftUI
import SwiftData
import PulsOxiKit

struct ContentView: View {
    @Environment(OxiSession.self) private var session
    @Query(sort: \MinuteAverage.minuteStart, order: .reverse) private var averages: [MinuteAverage]
    @State private var showDevices = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    statusCard
                    liveCard
                    historySection
                }
                .padding()
            }
            .navigationTitle("PulsOxi")
            .sheet(isPresented: $showDevices, onDismiss: { session.stopScan() }) {
                deviceSheet
            }
            .task {
                if ProcessInfo.processInfo.arguments.contains("-simulateReadings") {
                    session.startSimulation()
                }
            }
        }
    }

    private var statusText: String {
        switch session.state {
        case .idle: "Nicht verbunden"
        case .scanning: "Suche läuft …"
        case .connecting(let name): "Verbinde mit \(name) …"
        case .connected(let name): "Verbunden mit \(name)"
        case .unavailable: "Bluetooth nicht verfügbar"
        }
    }

    private var statusCard: some View {
        VStack(spacing: 12) {
            Text(statusText)
                .font(.headline)
            switch session.state {
            case .connected:
                Button("Trennen", role: .destructive) { session.disconnect() }
                    .buttonStyle(.bordered)
            case .idle, .unavailable:
                Button("Gerät suchen") {
                    session.startScan()
                    showDevices = true
                }
                .buttonStyle(.borderedProminent)
            case .scanning, .connecting:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var deviceSheet: some View {
        NavigationStack {
            List(session.devices) { device in
                Button(device.name) {
                    session.connect(device)
                    showDevices = false
                }
            }
            .navigationTitle("Geräte")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { showDevices = false }
                }
            }
            .overlay {
                if session.devices.isEmpty {
                    switch session.state {
                    case .unavailable:
                        Text("Bluetooth nicht verfügbar")
                    case .scanning:
                        ProgressView("Suche läuft …")
                    default:
                        ProgressView()
                    }
                }
            }
        }
    }

    private var liveCard: some View {
        HStack(spacing: 12) {
            metric("SpO₂", value: session.live?.spo2.map { String(format: "%.1f %%", $0) } ?? "—")
            metric("Puls", value: session.live?.pulse.map { String(format: "%.0f bpm", $0) } ?? "—")
            metric("Perfusion", value: session.live?.perfusionIndex.map { String(format: "%.1f %%", $0) } ?? "—")
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func metric(_ label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Minutenwerte")
                .font(.headline)
            if averages.isEmpty {
                Text("Noch keine Minutenwerte.")
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(averages.prefix(50)) { average in
                        historyRow(average)
                        Divider()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func historyRow(_ average: MinuteAverage) -> some View {
        HStack {
            Text(average.minuteStart.formatted(date: .omitted, time: .shortened))
            Spacer()
            Text(String(format: "%.1f %%", average.spo2))
                .monospacedDigit()
            Text(String(format: "%.0f bpm", average.pulse))
                .monospacedDigit()
            if average.healthSynced {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 8)
    }
}
