import Foundation
@preconcurrency import CoreBluetooth
import PulsOxiKit

enum OxiConnectionState: Equatable {
    case idle
    case scanning
    case connecting(String)
    case connected(String)
    case unavailable
}

struct OxiDevice: Identifiable, Equatable {
    let id: UUID
    let name: String
}

@MainActor
final class OxiBluetooth: NSObject {
    var onStateChange: ((OxiConnectionState) -> Void)?
    var onDevicesChange: (([OxiDevice]) -> Void)?
    var onReading: ((PLXMeasurement) -> Void)?
    var onDisconnect: (() -> Void)?

    private static let serviceUUID = CBUUID(string: "1822")
    private static let continuousUUID = CBUUID(string: "2A5F")
    private static let spotCheckUUID = CBUUID(string: "2A5E")

    private lazy var manager: CBCentralManager = CBCentralManager(delegate: self, queue: .main)
    private var peripheral: CBPeripheral?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var discovered: [UUID: OxiDevice] = [:]
    private var scanRequested = false
    private var expectedSubscriptions: Set<CBUUID> = []
    private var activeSubscriptions: Set<CBUUID> = []

    func startScan() {
        scanRequested = true
        discovered.removeAll()
        onDevicesChange?([])
        if manager.state == .poweredOn {
            onStateChange?(.scanning)
            manager.scanForPeripherals(withServices: nil)
        }
        // Otherwise wait for centralManagerDidUpdateState to start.
    }

    func stopScan() {
        scanRequested = false
        manager.stopScan()
        if peripheral == nil { onStateChange?(.idle) }
    }

    func connect(_ device: OxiDevice) {
        manager.stopScan()
        guard let found = peripherals[device.id] else {
            onStateChange?(.idle)
            return
        }
        peripheral = found
        found.delegate = self
        expectedSubscriptions.removeAll()
        activeSubscriptions.removeAll()
        onStateChange?(.connecting(device.name))
        manager.connect(found)
    }

    func disconnect() {
        if let peripheral { manager.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        expectedSubscriptions.removeAll()
        activeSubscriptions.removeAll()
        onStateChange?(.idle)
    }

    private func handleValue(_ data: Data, characteristic uuid: CBUUID) {
        let measurement: PLXMeasurement?
        if uuid == Self.continuousUUID {
            measurement = PLXParser.parseContinuous(data)
        } else if uuid == Self.spotCheckUUID {
            measurement = PLXParser.parseSpotCheck(data)
        } else {
            measurement = nil
        }
        guard let measurement else { return }
        onReading?(measurement)
    }
}

extension OxiBluetooth: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            switch central.state {
            case .poweredOn:
                if scanRequested {
                    onStateChange?(.scanning)
                    central.scanForPeripherals(withServices: nil)
                }
            case .unsupported, .unauthorized, .poweredOff:
                onStateChange?(.unavailable)
            default:
                break
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any],
                                    rssi RSSI: NSNumber) {
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let advertisesPLX = ((advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? [])
            .contains(CBUUID(string: "1822"))
        let rssi = RSSI.intValue
        MainActor.assumeIsolated {
            let rawName = peripheral.name ?? advertisedName
            let name = rawName.flatMap { $0.isEmpty ? nil : $0 }
            guard OxiDeviceFilter.isCandidate(name: name, advertisesPLX: advertisesPLX) else { return }
            let device = OxiDevice(id: peripheral.identifier,
                                   name: name ?? "PulsOximeter")
            if discovered[device.id] != nil {
                if !OxiProximityFilter.shouldKeep(rssi: rssi) {
                    discovered.removeValue(forKey: device.id)
                    peripherals.removeValue(forKey: device.id)
                    onDevicesChange?(Array(discovered.values))
                }
                return
            }
            guard OxiProximityFilter.shouldAdd(rssi: rssi) else { return }
            peripherals[device.id] = peripheral
            discovered[device.id] = device
            onDevicesChange?(Array(discovered.values))
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated {
            peripheral.discoverServices([Self.serviceUUID])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didFailToConnect peripheral: CBPeripheral,
                                    error: Error?) {
        MainActor.assumeIsolated {
            self.peripheral = nil
            expectedSubscriptions.removeAll()
            activeSubscriptions.removeAll()
            onStateChange?(.idle)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDisconnectPeripheral peripheral: CBPeripheral,
                                    error: Error?) {
        MainActor.assumeIsolated {
            self.peripheral = nil
            expectedSubscriptions.removeAll()
            activeSubscriptions.removeAll()
            onStateChange?(.idle)
            onDisconnect?()
        }
    }
}

extension OxiBluetooth: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            guard error == nil,
                  let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
                manager.cancelPeripheralConnection(peripheral)
                return
            }
            peripheral.discoverCharacteristics([Self.continuousUUID, Self.spotCheckUUID], for: service)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didDiscoverCharacteristicsFor service: CBService,
                                error: Error?) {
        MainActor.assumeIsolated {
            guard error == nil, let characteristics = service.characteristics else {
                manager.cancelPeripheralConnection(peripheral)
                return
            }
            let notifying = characteristics.filter {
                $0.properties.contains(.notify) || $0.properties.contains(.indicate)
            }
            guard !notifying.isEmpty else {
                manager.cancelPeripheralConnection(peripheral)
                return
            }
            expectedSubscriptions = Set(notifying.map(\.uuid))
            activeSubscriptions = []
            for characteristic in notifying {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didUpdateNotificationStateFor characteristic: CBCharacteristic,
                                error: Error?) {
        MainActor.assumeIsolated {
            guard error == nil, characteristic.isNotifying else {
                expectedSubscriptions.removeAll()
                activeSubscriptions.removeAll()
                manager.cancelPeripheralConnection(peripheral)
                return
            }
            guard expectedSubscriptions.contains(characteristic.uuid) else { return }
            activeSubscriptions.insert(characteristic.uuid)
            if activeSubscriptions == expectedSubscriptions {
                onStateChange?(.connected(peripheral.name ?? "PulsOximeter"))
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didUpdateValueFor characteristic: CBCharacteristic,
                                error: Error?) {
        MainActor.assumeIsolated {
            guard error == nil, let data = characteristic.value else { return }
            handleValue(data, characteristic: characteristic.uuid)
        }
    }
}
