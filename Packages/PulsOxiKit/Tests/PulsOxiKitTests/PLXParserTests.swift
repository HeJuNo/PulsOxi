import Foundation
import Testing
@testable import PulsOxiKit

struct PLXParserTests {
    @Test func sfloatConvertsPositiveValue() {
        #expect(PLXParser.sfloat(0x0061) == 97)
    }

    @Test func sfloatConvertsNegativeValue() {
        #expect(PLXParser.sfloat(0x0FFF) == -1)
    }

    @Test func sfloatConvertsNegativeExponent() {
        let value = PLXParser.sfloat(0xF00C)
        #expect(abs((value ?? 0) - 1.2) < 0.0001)
    }

    @Test func sfloatSpecialValuesAreNil() {
        for raw: UInt16 in [0x07FF, 0x0800, 0x07FE, 0x0802] {
            #expect(PLXParser.sfloat(raw) == nil)
        }
    }

    @Test func continuousMinimalPacket() {
        let measurement = PLXParser.parseContinuous(Data([0x00, 0x61, 0x00, 0x48, 0x00]))
        #expect(measurement?.spo2 == 97)
        #expect(measurement?.pulse == 72)
        #expect(measurement?.perfusionIndex == nil)
    }

    @Test func continuousWithPerfusionIndex() {
        let measurement = PLXParser.parseContinuous(Data([0x10, 0x61, 0x00, 0x48, 0x00, 0x0C, 0xF0]))
        let pi = measurement?.perfusionIndex ?? 0
        #expect(abs(pi - 1.2) < 0.0001)
    }

    @Test func continuousSkipsOptionalFieldsBeforePI() {
        let data = Data([0x1F, 0x61, 0x00, 0x48, 0x00,
                         0, 0, 0, 0, 0, 0, 0, 0,
                         0, 0,
                         0, 0, 0,
                         0x0C, 0xF0])
        let measurement = PLXParser.parseContinuous(data)
        #expect(measurement?.spo2 == 97)
        let pi = measurement?.perfusionIndex ?? 0
        #expect(abs(pi - 1.2) < 0.0001)
    }

    @Test func continuousTooShortIsNil() {
        #expect(PLXParser.parseContinuous(Data([0x00, 0x61, 0x00, 0x48])) == nil)
    }

    @Test func continuousTruncatedOptionalFieldIsNil() {
        #expect(PLXParser.parseContinuous(Data([0x10, 0x61, 0x00, 0x48, 0x00])) == nil)
    }

    @Test func spotCheckWithTimestampAndPI() {
        let data = Data([0x09, 0x61, 0x00, 0x48, 0x00,
                         0, 0, 0, 0, 0, 0, 0,
                         0x0C, 0xF0])
        let measurement = PLXParser.parseSpotCheck(data)
        #expect(measurement?.spo2 == 97)
        #expect(measurement?.pulse == 72)
        let pi = measurement?.perfusionIndex ?? 0
        #expect(abs(pi - 1.2) < 0.0001)
    }

    @Test func spotCheckMinimalPacket() {
        let measurement = PLXParser.parseSpotCheck(Data([0x00, 0x61, 0x00, 0x48, 0x00]))
        #expect(measurement?.spo2 == 97)
        #expect(measurement?.perfusionIndex == nil)
    }
}
