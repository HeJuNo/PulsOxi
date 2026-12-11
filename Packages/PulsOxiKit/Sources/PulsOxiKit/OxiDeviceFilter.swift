import Foundation

public enum OxiDeviceFilter {
    private static let nameHints = [
        "pm 100", "pm100", "pulsox", "oximeter", "spo2", "choicemmed", "md300"
    ]

    public static func isCandidate(name: String?, advertisesPLX: Bool) -> Bool {
        if advertisesPLX { return true }
        guard let name, !name.isEmpty else { return false }
        let lower = name.lowercased()
        return nameHints.contains { lower.contains($0) }
    }
}
