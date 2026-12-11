import Foundation

enum RememberedDeviceStore {
    private static let idKey = "PulsOxi.rememberedDeviceID"
    private static let nameKey = "PulsOxi.rememberedDeviceName"

    static var id: UUID? {
        UserDefaults.standard.string(forKey: idKey).flatMap(UUID.init(uuidString:))
    }

    static var name: String? {
        UserDefaults.standard.string(forKey: nameKey)
    }

    static func save(id: UUID, name: String) {
        UserDefaults.standard.set(id.uuidString, forKey: idKey)
        UserDefaults.standard.set(name, forKey: nameKey)
    }
}
