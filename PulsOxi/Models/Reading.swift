import Foundation
import SwiftData

@Model
final class Reading {
    var timestamp: Date
    var spo2: Double?
    var pulse: Double?
    var perfusionIndex: Double?

    init(timestamp: Date, spo2: Double?, pulse: Double?, perfusionIndex: Double?) {
        self.timestamp = timestamp
        self.spo2 = spo2
        self.pulse = pulse
        self.perfusionIndex = perfusionIndex
    }
}
