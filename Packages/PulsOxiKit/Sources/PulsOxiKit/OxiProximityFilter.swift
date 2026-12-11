import Foundation

public enum OxiProximityFilter {
    public static let addThreshold = -60
    public static let keepThreshold = -72

    public static func shouldAdd(rssi: Int) -> Bool {
        rssi < 0 && rssi >= addThreshold
    }

    public static func shouldKeep(rssi: Int) -> Bool {
        rssi < 0 && rssi >= keepThreshold
    }
}
