import Foundation
import SwiftUI
import SwiftData
import UIKit
import Charts
import PulsOxiKit

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TabView {
            Tab("Übersicht", systemImage: "waveform.path.ecg") {
                DashboardView()
            }
            Tab("Minutenwerte", systemImage: "list.bullet.rectangle") {
                MinutesView()
            }
        }
        .tint(colorScheme == .dark ? .pulsoxiAccentDark : .pulsoxiAccent)
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

struct DashboardView: View {
    @Environment(OxiSession.self) private var session
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \MinuteAverage.minuteStart, order: .reverse) private var averages: [MinuteAverage]
    @State private var showDevices = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroValueSize: CGFloat = 56

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    heroCard
                    if !chartData.isEmpty {
                        trendCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(AmbientBackground().ignoresSafeArea())
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .navigationTitle("PulsOxi")
            .safeAreaInset(edge: .bottom) {
                actionButton
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }
            .sheet(isPresented: $showDevices, onDismiss: { session.stopScan() }) {
                deviceSheet
            }
            .task {
#if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-simulateReadings") {
                    session.startSimulation()
                    return
                }
#endif
                session.autoConnect()
            }
        }
        .onChange(of: session.state) { _, _ in
            UIAccessibility.post(notification: .announcement, argument: statusText)
        }
    }

    private var accent: Color {
        colorScheme == .dark ? .pulsoxiAccentDark : .pulsoxiAccent
    }

    private var perfusionTint: Color {
        colorScheme == .dark ? Color(white: 0.72) : .pulsoxiMint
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

    private var heroCard: some View {
        VStack(spacing: 24) {
            heroStatus
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 24) {
                    spo2Block
                    secondaryMetrics
                }
            } else {
                HStack(spacing: 20) {
                    spo2Ring
                    secondaryMetrics
                }
            }
        }
        .padding(24)
        .background { heroBackground }
    }

    private var heroStatus: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(statusText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .truncationMode(.middle)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Spacer(minLength: 0)
            if session.live != nil {
                Text("Live")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.12), in: .capsule)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var heroBackground: some View {
        RoundedRectangle(cornerRadius: 32, style: .continuous)
            .fill(
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(white: 0.16), Color(white: 0.09)]
                        : [Color.white,
                           Color(red: 1.0, green: 0.96, blue: 0.96)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(.white.opacity(colorScheme == .dark ? 0.06 : 0),
                                  lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.07),
                    radius: 24, y: 12)
    }

    private var spo2Ring: some View {
        let fraction = min(max((session.live?.spo2 ?? 0) / 100, 0), 1)
        return ZStack {
            Circle()
                .stroke(.primary.opacity(0.06), lineWidth: 14)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    AngularGradient(
                        colors: [accent,
                                 colorScheme == .dark
                                     ? Color(red: 0.96, green: 0.62, blue: 0.52)
                                     : Color(red: 1.0, green: 0.55, blue: 0.45),
                                 accent],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 14, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: accent.opacity(colorScheme == .dark ? 0.18 : 0.35), radius: 8, y: 2)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: fraction)
            VStack(spacing: 4) {
                Text("SpO₂")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(spo2Whole)
                        .font(.system(size: heroValueSize, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("%")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(width: 170, height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spo2AccessibilityLabel)
    }

    private var spo2Block: some View {
        VStack(spacing: 6) {
            Text("SpO₂")
                .font(.headline)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(spo2Whole)
                    .font(.system(size: heroValueSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("%")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text("Sauerstoffsättigung")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spo2AccessibilityLabel)
    }

    private var spo2AccessibilityLabel: String {
        session.live?.spo2.map { "Sauerstoffsättigung \(OxiFormat.spo2($0))" }
            ?? "Sauerstoffsättigung, kein Wert"
    }

    private var secondaryMetrics: some View {
        VStack(spacing: 12) {
            metricTile(icon: "heart.fill", tint: accent,
                       label: "Puls (bpm)", value: pulseNumber,
                       accessibilityLabel: "Puls, \(pulseText)")
            metricTile(icon: "waveform.path.ecg", tint: perfusionTint,
                       label: "Perfusion", value: perfusionText,
                       accessibilityLabel: "Perfusionsindex, \(perfusionText)")
        }
        .frame(maxWidth: .infinity)
    }

    private func metricTile(icon: String, tint: Color, label: String, value: String,
                            accessibilityLabel: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(value)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(reduceMotion ? .identity : .numericText())
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel ?? "\(label), \(value)")
    }

    private var chartData: [MinuteAverage] {
        Array(Array(averages.prefix(30)).reversed())
    }

    private var chartStats: (mean: Double, min: Double, max: Double)? {
        let values = chartData.map(\.spo2)
        guard let minimum = values.min(), let maximum = values.max() else { return nil }
        return (values.reduce(0, +) / Double(values.count), minimum, maximum)
    }

    private var spo2Domain: ClosedRange<Double> {
        let values = chartData.map(\.spo2)
        guard let minimum = values.min(), let maximum = values.max() else { return 90...100 }
        let lower = max(0, floor(minimum) - 2)
        let upper = min(100, max(lower + 4, ceil(maximum) + 2))
        return lower...upper
    }

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Verlauf")
                    .font(.headline)
                Spacer()
                Text("Letzte 30 Minuten")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart {
                ForEach(chartData, id: \.minuteStart) { average in
                    AreaMark(
                        x: .value("Zeit", average.minuteStart),
                        y: .value("SpO₂", average.spo2)
                    )
                    .foregroundStyle(
                        LinearGradient(colors: [accent.opacity(colorScheme == .dark ? 0.12 : 0.16),
                                                accent.opacity(0.01)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    LineMark(
                        x: .value("Zeit", average.minuteStart),
                        y: .value("SpO₂", average.spo2)
                    )
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                }
                if let latest = chartData.last {
                    PointMark(
                        x: .value("Zeit", latest.minuteStart),
                        y: .value("SpO₂", latest.spo2)
                    )
                    .foregroundStyle(accent)
                    .symbolSize(50)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: spo2Domain)
            .frame(height: 110)
            .clipped()
            .accessibilityHidden(true)

            if let stats = chartStats {
                HStack(spacing: 16) {
                    stat("Ø", value: stats.mean)
                    stat("Min", value: stats.min)
                    stat("Max", value: stats.max)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Durchschnitt \(OxiFormat.spo2(stats.mean)), Minimum \(OxiFormat.spo2(stats.min)), Maximum \(OxiFormat.spo2(stats.max))")
            }
        }
        .padding(20)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func stat(_ label: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(OxiFormat.spo2(value, fractionDigits: 0))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var spo2Whole: String {
        session.live?.spo2.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—"
    }

    private var pulseText: String {
        session.live?.pulse.map(OxiFormat.pulse) ?? "—"
    }

    private var pulseNumber: String {
        session.live?.pulse.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—"
    }

    private var perfusionText: String {
        session.live?.perfusionIndex.map(OxiFormat.perfusion) ?? "—"
    }

    @ViewBuilder
    private var actionButton: some View {
        switch session.state {
        case .connected:
            Button {
                session.disconnect()
            } label: {
                Label("Trennen", systemImage: "xmark.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(.primary)
        case .idle:
            Button {
                session.startScan()
                showDevices = true
            } label: {
                Label("Gerät suchen", systemImage: "antenna.radiowaves.left.and.right")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
        case .unavailable:
            Button {
                session.startScan()
                showDevices = true
            } label: {
                Label("Erneut versuchen", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
        case .scanning:
            Button {
                session.stopScan()
            } label: {
                Label("Suche abbrechen", systemImage: "xmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(.primary)
        case .connecting:
            Button {
                session.disconnect()
            } label: {
                Label("Verbindung abbrechen", systemImage: "xmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(.primary)
        }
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
                            "Keine passenden Geräte gefunden",
                            systemImage: "dot.radiowaves.left.and.right",
                            description: Text("Pulsoximeter einschalten und nah an das iPhone halten.")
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
            if colorScheme == .dark {
                LinearGradient(
                    colors: [Color(white: 0.035), Color(white: 0.10)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.05), .clear],
                    center: .topTrailing,
                    startRadius: 20,
                    endRadius: 420
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.03), .clear],
                    center: .bottomLeading,
                    startRadius: 20,
                    endRadius: 360
                )
            } else {
                LinearGradient(
                    colors: [Color(red: 0.95, green: 0.97, blue: 1.0),
                             Color(red: 0.90, green: 0.93, blue: 0.97)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [Color.pulsoxiAccent.opacity(0.10), .clear],
                    center: .topTrailing,
                    startRadius: 20,
                    endRadius: 420
                )
                RadialGradient(
                    colors: [Color.pulsoxiMint.opacity(0.08), .clear],
                    center: .bottomLeading,
                    startRadius: 20,
                    endRadius: 360
                )
            }
        }
    }
}

extension Color {
    static let pulsoxiAccent = Color(red: 0.95, green: 0.33, blue: 0.36)
    static let pulsoxiAccentDark = Color(red: 0.82, green: 0.40, blue: 0.38)
    static let pulsoxiMint = Color(red: 0.24, green: 0.91, blue: 0.79)
}
