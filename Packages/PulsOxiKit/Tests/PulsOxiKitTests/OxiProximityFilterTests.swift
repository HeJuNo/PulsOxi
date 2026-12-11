import Testing
@testable import PulsOxiKit

struct OxiProximityFilterTests {
    @Test func strongSignalsAreAdded() {
        #expect(OxiProximityFilter.shouldAdd(rssi: -40))
        #expect(OxiProximityFilter.shouldAdd(rssi: -60))
    }

    @Test func weakOrInvalidSignalsAreNotAdded() {
        #expect(!OxiProximityFilter.shouldAdd(rssi: -61))
        #expect(!OxiProximityFilter.shouldAdd(rssi: -80))
        #expect(!OxiProximityFilter.shouldAdd(rssi: 0))
        #expect(!OxiProximityFilter.shouldAdd(rssi: 127))
    }

    @Test func hysteresisKeepsDevicesUntilTheyLeave() {
        #expect(OxiProximityFilter.shouldKeep(rssi: -65))
        #expect(OxiProximityFilter.shouldKeep(rssi: -72))
        #expect(!OxiProximityFilter.shouldKeep(rssi: -73))
        #expect(!OxiProximityFilter.shouldKeep(rssi: 0))
        #expect(!OxiProximityFilter.shouldKeep(rssi: 127))
    }
}
