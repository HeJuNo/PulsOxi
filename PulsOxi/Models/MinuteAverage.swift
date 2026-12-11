import Foundation
import SwiftData

@Model
final class MinuteAverage {
    @Attribute(.unique) var minuteStart: Date
    var spo2: Double
    var pulse: Double
    var sampleCount: Int
    var healthSynced: Bool

    init(minuteStart: Date, spo2: Double, pulse: Double, sampleCount: Int, healthSynced: Bool = false) {
        self.minuteStart = minuteStart
        self.spo2 = spo2
        self.pulse = pulse
        self.sampleCount = sampleCount
        self.healthSynced = healthSynced
    }
}
