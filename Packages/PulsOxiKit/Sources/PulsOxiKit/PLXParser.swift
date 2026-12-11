import Foundation

public struct PLXMeasurement: Equatable, Sendable {
    public let spo2: Double?
    public let pulse: Double?
    public let perfusionIndex: Double?

    public init(spo2: Double?, pulse: Double?, perfusionIndex: Double?) {
        self.spo2 = spo2
        self.pulse = pulse
        self.perfusionIndex = perfusionIndex
    }
}

public enum PLXParser {
    public static func sfloat(_ raw: UInt16) -> Double? {
        switch raw {
        case 0x07FF, 0x0800, 0x07FE, 0x0802: return nil
        default: break
        }
        var exponent = Int(raw >> 12)
        var mantissa = Int(raw & 0x0FFF)
        if exponent >= 8 { exponent -= 16 }
        if mantissa >= 0x0800 { mantissa -= 0x1000 }
        return Double(mantissa) * pow(10, Double(exponent))
    }

    public static func parseContinuous(_ data: Data) -> PLXMeasurement? {
        let bytes = [UInt8](data)
        guard bytes.count >= 5 else { return nil }
        let flags = bytes[0]
        var offset = 5
        if flags & 0x01 != 0 { offset += 4 }  // SpO2PR-Fast
        if flags & 0x02 != 0 { offset += 4 }  // SpO2PR-Slow
        if flags & 0x04 != 0 { offset += 2 }  // Measurement Status
        if flags & 0x08 != 0 { offset += 3 }  // Device and Sensor Status
        guard offset <= bytes.count else { return nil }
        var pi: Double?
        if flags & 0x10 != 0 {                // Pulse Amplitude Index
            guard offset + 2 <= bytes.count else { return nil }
            pi = sfloat(u16(bytes, offset))
        }
        return PLXMeasurement(spo2: sfloat(u16(bytes, 1)),
                              pulse: sfloat(u16(bytes, 3)),
                              perfusionIndex: pi)
    }

    public static func parseSpotCheck(_ data: Data) -> PLXMeasurement? {
        let bytes = [UInt8](data)
        guard bytes.count >= 5 else { return nil }
        let flags = bytes[0]
        var offset = 5
        if flags & 0x01 != 0 { offset += 7 }  // Timestamp
        if flags & 0x02 != 0 { offset += 2 }  // Measurement Status
        if flags & 0x04 != 0 { offset += 3 }  // Device and Sensor Status
        guard offset <= bytes.count else { return nil }
        var pi: Double?
        if flags & 0x08 != 0 {                // Pulse Amplitude Index
            guard offset + 2 <= bytes.count else { return nil }
            pi = sfloat(u16(bytes, offset))
        }
        return PLXMeasurement(spo2: sfloat(u16(bytes, 1)),
                              pulse: sfloat(u16(bytes, 3)),
                              perfusionIndex: pi)
    }

    private static func u16(_ bytes: [UInt8], _ index: Int) -> UInt16 {
        UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8
    }
}
