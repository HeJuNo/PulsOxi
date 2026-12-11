import Foundation
import Testing
@testable import PulsOxiKit

private func reading(_ spo2: Double?, _ pulse: Double?, at second: TimeInterval) -> OxiReading {
    OxiReading(spo2: spo2, pulse: pulse, timestamp: Date(timeIntervalSince1970: second))
}

struct MinuteAggregatorTests {
    @Test func emitsPreviousMinuteWhenNextMinuteStarts() {
        var aggregator = MinuteAggregator(minimumSamples: 2)
        #expect(aggregator.add(reading(97, 70, at: 60)) == nil)
        #expect(aggregator.add(reading(98, 72, at: 61)) == nil)
        let summary = aggregator.add(reading(96, 80, at: 120))
        #expect(summary?.minuteStart == Date(timeIntervalSince1970: 60))
        #expect(summary?.spo2 == 97.5)
        #expect(summary?.pulse == 71)
        #expect(summary?.sampleCount == 2)
    }

    @Test func ignoresZeroAndNilValues() {
        var aggregator = MinuteAggregator(minimumSamples: 1)
        #expect(aggregator.add(reading(0, 70, at: 60)) == nil)
        #expect(aggregator.add(reading(97, 0, at: 61)) == nil)
        #expect(aggregator.add(reading(nil, 70, at: 62)) == nil)
        #expect(aggregator.add(reading(97, nil, at: 63)) == nil)
        #expect(aggregator.finish() == nil)
    }

    @Test func finishEmitsPendingMinute() {
        var aggregator = MinuteAggregator(minimumSamples: 1)
        _ = aggregator.add(reading(97, 70, at: 60))
        let summary = aggregator.finish()
        #expect(summary?.minuteStart == Date(timeIntervalSince1970: 60))
        #expect(summary?.spo2 == 97)
        #expect(summary?.sampleCount == 1)
    }

    @Test func finishBelowMinimumReturnsNil() {
        var aggregator = MinuteAggregator(minimumSamples: 2)
        _ = aggregator.add(reading(97, 70, at: 60))
        #expect(aggregator.finish() == nil)
    }

    @Test func emptyFinishIsNil() {
        var aggregator = MinuteAggregator()
        #expect(aggregator.finish() == nil)
    }

    @Test func minuteBoundarySplitsBuckets() {
        var aggregator = MinuteAggregator(minimumSamples: 1)
        _ = aggregator.add(reading(97, 70, at: 119.9))
        let summary = aggregator.add(reading(96, 68, at: 120.0))
        #expect(summary?.minuteStart == Date(timeIntervalSince1970: 60))
        #expect(summary?.spo2 == 97)
    }

    @Test func invalidReadingsDoNotCloseBucket() {
        var aggregator = MinuteAggregator(minimumSamples: 1)
        _ = aggregator.add(reading(97, 70, at: 60))
        #expect(aggregator.add(reading(0, 0, at: 120)) == nil)
        let summary = aggregator.add(reading(95, 65, at: 121))
        #expect(summary?.minuteStart == Date(timeIntervalSince1970: 60))
        #expect(summary?.spo2 == 97)
    }

    @Test func averagesRoundToOneDecimal() {
        var aggregator = MinuteAggregator(minimumSamples: 2)
        _ = aggregator.add(reading(97.0, 70, at: 60))
        _ = aggregator.add(reading(97.5, 70, at: 61))
        let summary = aggregator.add(reading(90, 70, at: 120))
        #expect(summary?.spo2 == 97.3)
    }

    @Test func defaultMinimumIsFive() {
        var aggregator = MinuteAggregator()
        for second in 60..<64 { _ = aggregator.add(reading(97, 70, at: Double(second))) }
        #expect(aggregator.add(reading(96, 70, at: 120)) == nil) // 4 samples → discarded
        for second in 121..<125 { _ = aggregator.add(reading(97, 70, at: Double(second))) }
        #expect(aggregator.finish()?.sampleCount == 5)
    }

    @Test func healthSpo2FractionIsPercentOverHundred() {
        var aggregator = MinuteAggregator(minimumSamples: 1)
        _ = aggregator.add(reading(97.5, 70, at: 60))
        #expect(aggregator.finish()?.healthSpo2Fraction == 0.975)
    }
}
