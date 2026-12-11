import Foundation
import SwiftUI
import SwiftData
import UIKit
import PulsOxiKit

struct ContentView: View {
    @Environment(OxiSession.self) private var session
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \MinuteAverage.minuteStart, order: .reverse) private var averages: [MinuteAverage]
    @State private var showDevices = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    vitalsCard
                    historySection
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(AmbientBackground().ignoresSafeArea())
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .navigationTitle("PulsOxi")
            .safeAreaInset(edge: .bottom) {
                controls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }
            .sheet(isPresented: $showDevices, onDismiss: { session.stopScan() }) {
                deviceSheet
            }
            .task {
                if ProcessInfo.processInfo.arguments.contains("-simulateReadings") {
                    session.startSimulation()
                }
            }
        }
        .tint(.pulsoxiAccent)
        .onChange(of: session.state) { _, _ in
            UIAccessibility.post(notification: .announcement, argument: statusText)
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

    private var statusColor: Color {
        switch session.state {
        case .connected: .green
        case .scanning, .connecting: .orange
        case .unavailable: .red
        case .idle: .secondary
        }
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(statusText)
                .font(.subheadline.weight(.medium))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.background.secondary, in: .capsule)
        .accessibilityElement(children: .combine)
    }

    private var controls: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    statusPill.frame(maxWidth: .infinity)
                    actionButton.frame(maxWidth: .infinity)
                }
            } else {
                HStack(spacing: 12) {
                    statusPill
                    Spacer(minLength: 0)
                    actionButton
                }
            }
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        switch session.state {
        case .connected:
            Button("Trennen") { session.disconnect() }
                .buttonStyle(.glass)
        case .idle:
            Button("Gerät suchen") {
                session.startScan()
                showDevices = true
            }
            .buttonStyle(.glassProminent)
        case .unavailable:
            Button("Erneut versuchen") {
                session.startScan()
                showDevices = true
            }
            .buttonStyle(.glassProminent)
        case .scanning:
            Button("Abbrechen") { session.stopScan() }
                .buttonStyle(.glass)
        case .connecting:
            Button("Abbrechen") { session.disconnect() }
                .buttonStyle(.glass)
        }
    }

    private var vitalsCard: some View {
        VStack(spacing: 20) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 16) {
                    metric(icon: "lungs.fill", label: "SpO₂",
                           accessibleLabel: "Sauerstoffsättigung", value: spo2Text)
                    Divider()
                    metric(icon: "heart.fill", label: "Puls",
                           accessibleLabel: "Puls", value: pulseText)
                    Divider()
                    metric(icon: "waveform.path.ecg", label: "Perfusion",
                           accessibleLabel: "Perfusionsindex", value: perfusionText)
                }
            } else {
                HStack(spacing: 12) {
                    metric(icon: "lungs.fill", label: "SpO₂",
                           accessibleLabel: "Sauerstoffsättigung", value: spo2Text)
                    metric(icon: "heart.fill", label: "Puls",
                           accessibleLabel: "Puls", value: pulseText)
                    metric(icon: "waveform.path.ecg", label: "Perfusion",
                           accessibleLabel: "Perfusionsindex", value: perfusionText)
                }
            }
        }
        .padding(20)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 28))
    }

    private func metric(icon: String, label: String, accessibleLabel: String, value: String) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .accessibilityHidden(true)
                Text(label)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(accessibleLabel), \(value)")
    }

    private var spo2Text: String {
        session.live?.spo2.map(formatSpo2) ?? "—"
    }

    private var pulseText: String {
        session.live?.pulse.map(formatPulse) ?? "—"
    }

    private var perfusionText: String {
        session.live?.perfusionIndex.map(formatPerfusion) ?? "—"
    }

    private func formatSpo2(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + " %"
    }

    private func formatPulse(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0))) + " bpm"
    }

    private func formatPerfusion(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + " %"
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Minutenwerte")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if averages.isEmpty {
                ContentUnavailableView(
                    "Noch keine Minutenwerte",
                    systemImage: "waveform.path.ecg",
                    description: Text("Verbinde das Pulsoximeter und starte eine Messung.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 28))
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(averages.prefix(50).enumerated()), id: \.element.id) { index, average in
                        historyRow(average)
                        if index < min(averages.count, 50) - 1 {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 28))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func historyRow(_ average: MinuteAverage) -> some View {
        let time = average.minuteStart.formatted(date: .omitted, time: .shortened)
        let spo2 = formatSpo2(average.spo2)
        let pulse = formatPulse(average.pulse)
        let health = average.healthSynced ? ", in Health gespeichert" : ""
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    Text(time)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    HStack(spacing: 12) {
                        Text(spo2)
                            .font(.subheadline.weight(.medium))
                            .monospacedDigit()
                        Text(pulse)
                            .font(.subheadline.weight(.medium))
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
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Spacer(minLength: 0)
                    Text(spo2)
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                    Text(pulse)
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                    if average.healthSynced {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time), Sauerstoffsättigung \(spo2), Puls \(pulse)\(health)")
    }

    private var deviceSheet: some View {
        NavigationStack {
            List(session.devices) { device in
                Button {
                    session.connect(device)
                    showDevices = false
                } label: {
                    Label(device.name, systemImage: "dot.radiowaves.left.and.right")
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
                        ContentUnavailableView("Bluetooth nicht verfügbar",
                                               systemImage: "antenna.radiowaves.left.and.right.slash")
                    case .scanning:
                        ProgressView("Suche läuft …")
                    case .idle:
                        ContentUnavailableView(
                            "Keine Geräte gefunden",
                            systemImage: "dot.radiowaves.left.and.right",
                            description: Text("Pulsoximeter einschalten und erneut suchen.")
                        )
                    default:
                        ProgressView()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct AmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(red: 0.03, green: 0.05, blue: 0.09),
                       Color(red: 0.08, green: 0.13, blue: 0.22)]
                    : [Color(red: 0.95, green: 0.97, blue: 1.0),
                       Color(red: 0.90, green: 0.93, blue: 0.97)],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Color.pulsoxiAccent.opacity(colorScheme == .dark ? 0.18 : 0.10), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 420
            )
        }
    }
}

extension Color {
    static let pulsoxiAccent = Color(red: 0.95, green: 0.33, blue: 0.36)
}
