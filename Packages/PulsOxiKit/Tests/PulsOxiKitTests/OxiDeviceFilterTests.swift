import Testing
@testable import PulsOxiKit

struct OxiDeviceFilterTests {
    @Test func plxServiceIsCandidateEvenWithoutName() {
        #expect(OxiDeviceFilter.isCandidate(name: nil, advertisesPLX: true))
    }

    @Test func namedPulseOximeterIsCandidate() {
        #expect(OxiDeviceFilter.isCandidate(name: "PM 100 connect", advertisesPLX: false))
        #expect(OxiDeviceFilter.isCandidate(name: "PM100", advertisesPLX: false))
        #expect(OxiDeviceFilter.isCandidate(name: "ChoiceMMed MD300C208S", advertisesPLX: false))
        #expect(OxiDeviceFilter.isCandidate(name: "Pulsoximeter", advertisesPLX: false))
        #expect(OxiDeviceFilter.isCandidate(name: "SpO2 Monitor", advertisesPLX: false))
    }

    @Test func unrelatedDevicesAreFilteredOut() {
        #expect(!OxiDeviceFilter.isCandidate(name: "AirPods Pro", advertisesPLX: false))
        #expect(!OxiDeviceFilter.isCandidate(name: "Logitech MX Keys", advertisesPLX: false))
        #expect(!OxiDeviceFilter.isCandidate(name: "Medisana Scale", advertisesPLX: false))
        #expect(!OxiDeviceFilter.isCandidate(name: nil, advertisesPLX: false))
    }

    @Test func emptyNameIsNotCandidate() {
        #expect(!OxiDeviceFilter.isCandidate(name: "", advertisesPLX: false))
    }
}
