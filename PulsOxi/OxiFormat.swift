import Foundation

enum OxiFormat {
    static func spo2(_ value: Double, fractionDigits: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(fractionDigits))) + " %"
    }

    static func pulse(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0))) + " bpm"
    }

    static func perfusion(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + " %"
    }
}
