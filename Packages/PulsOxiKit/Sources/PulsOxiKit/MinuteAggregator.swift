import Foundation

public struct OxiReading: Equatable, Sendable {
    public var spo2: Double?
    public var pulse: Double?
    public var perfusionIndex: Double?
    public var timestamp: Date

    public init(spo2: Double? = nil, pulse: Double? = nil,
                perfusionIndex: Double? = nil, timestamp: Date) {
        self.spo2 = spo2
        self.pulse = pulse
        self.perfusionIndex = perfusionIndex
        self.timestamp = timestamp
    }
}

public struct MinuteSummary: Equatable, Sendable {
    public let minuteStart: Date
    public let spo2: Double
    public let pulse: Double
    public let sampleCount: Int

    public init(minuteStart: Date, spo2: Double, pulse: Double, sampleCount: Int) {
        self.minuteStart = minuteStart
        self.spo2 = spo2
        self.pulse = pulse
        self.sampleCount = sampleCount
    }

    public var healthSpo2Fraction: Double { spo2 / 100 }
}

public struct MinuteAggregator: Sendable {
    public let minimumSamples: Int
    private var bucketStart: Date?
    private var spo2Sum = 0.0
    private var pulseSum = 0.0
    private var count = 0

    public init(minimumSamples: Int = 5) {
        self.minimumSamples = minimumSamples
    }

    public mutating func add(_ reading: OxiReading) -> MinuteSummary? {
        guard let spo2 = reading.spo2, let pulse = reading.pulse,
              spo2 > 0, pulse > 0 else { return nil }
        let start = Self.minuteStart(for: reading.timestamp)
        if let current = bucketStart, current != start {
            let finished = makeSummary()
            reset()
            bucketStart = start
            spo2Sum = spo2
            pulseSum = pulse
            count = 1
            return finished
        }
        if bucketStart == nil { bucketStart = start }
        spo2Sum += spo2
        pulseSum += pulse
        count += 1
        return nil
    }

    public mutating func finish() -> MinuteSummary? {
        let finished = makeSummary()
        reset()
        return finished
    }

    private mutating func makeSummary() -> MinuteSummary? {
        guard let start = bucketStart, count >= minimumSamples else { return nil }
        return MinuteSummary(minuteStart: start,
                             spo2: Self.round(spo2Sum / Double(count)),
                             pulse: Self.round(pulseSum / Double(count)),
                             sampleCount: count)
    }

    private mutating func reset() {
        bucketStart = nil
        spo2Sum = 0
        pulseSum = 0
        count = 0
    }

    private static func round(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    private static func minuteStart(for date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.down) * 60)
    }
}
