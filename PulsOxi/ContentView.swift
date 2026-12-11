import Foundation
import SwiftUI
import SwiftData
import PulsOxiKit

struct ContentView: View {
    @Environment(OxiSession.self) private var session
    @Query(sort: \MinuteAverage.minuteStart, order: .reverse) private var averages: [MinuteAverage]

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
            .task {
                if ProcessInfo.processInfo.arguments.contains("-simulateReadings") {
                    session.startSimulation()
                }
            }
        }
    }

    private var statusCard: some View {
        VStack(spacing: 8) {
            Text("Nicht verbunden")
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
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
