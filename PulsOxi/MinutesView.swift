import Foundation
import SwiftUI
import SwiftData
import PulsOxiKit

struct MinutesView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: \MinuteAverage.minuteStart, order: .reverse) private var averages: [MinuteAverage]

    var body: some View {
        NavigationStack {
            Group {
                if averages.isEmpty {
                    ContentUnavailableView(
                        "Noch keine Minutenwerte",
                        systemImage: "waveform.path.ecg",
                        description: Text("Verbinde das Pulsoximeter und starte eine Messung.")
                    )
                } else {
                    List {
                        ForEach(daySections) { section in
                            Section {
                                ForEach(section.items) { average in
                                    row(average)
                                }
                            } header: {
                                Text(section.day.formatted(date: .abbreviated, time: .omitted))
                            } footer: {
                                Text("\(section.items.count) Minuten")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Minutenwerte")
        }
    }

    private struct DaySection: Identifiable {
        let day: Date
        let items: [MinuteAverage]
        var id: Date { day }
    }

    private var daySections: [DaySection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: averages) { calendar.startOfDay(for: $0.minuteStart) }
        return grouped.keys.sorted(by: >).map { day in
            DaySection(day: day,
                       items: (grouped[day] ?? []).sorted { $0.minuteStart > $1.minuteStart })
        }
    }

    private func row(_ average: MinuteAverage) -> some View {
        let time = average.minuteStart.formatted(date: .omitted, time: .shortened)
        let spo2 = OxiFormat.spo2(average.spo2)
        let pulse = OxiFormat.pulse(average.pulse)
        let health = average.healthSynced ? ", in Health gespeichert" : ""
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(time)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    HStack(spacing: 12) {
                        Text(spo2)
                            .monospacedDigit()
                        Text(pulse)
                            .monospacedDigit()
                        Spacer(minLength: 0)
                        if average.healthSynced {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
            } else {
                HStack(spacing: 16) {
                    Text(time)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Spacer(minLength: 0)
                    Text(spo2)
                        .monospacedDigit()
                    Text(pulse)
                        .monospacedDigit()
                    if average.healthSynced {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time), Sauerstoffsättigung \(spo2), Puls \(pulse)\(health)")
    }
}
