import Foundation
import CoreBluetooth
import os

private let log = Logger(subsystem: "com.pachu.ledcontrol", category: "ble")

/// Connects to the LEDDMX light and writes protocol frames to characteristic FFE1.
final class BLEManager: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "FFE0")
    static let charUUID = CBUUID(string: "FFE1")
    static let namePrefix = "LEDDMX"
    private static let idKey = "led.peripheral.id"

    @Published private(set) var connected = false {
        didSet { log.info("connected=\(self.connected, privacy: .public)") }
    }
    @Published private(set) var status = "Starting…" {
        didSet { log.info("status=\(self.status, privacy: .public)") }
    }

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var pending: [Data] = []

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)  // callbacks on main queue
    }

    // MARK: public API
    func send(_ data: Data) {
        if let p = peripheral, let c = writeChar, connected {
            p.writeValue(data, for: c, type: .withoutResponse)
        } else {
            if pending.count < 16 { pending.append(data) }
            ensureConnection()
        }
    }

    func reconnect() {
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        peripheral = nil
        writeChar = nil
        connected = false
        status = "Reconnecting…"
        ensureConnection()
    }

    // MARK: connection
    private func ensureConnection() {
        guard central.state == .poweredOn else { return }
        if let p = peripheral {
            if p.state != .connected { central.connect(p) }
        } else {
            startScan()
        }
    }

    private func startScan() {
        // Fast path: reconnect to the previously-found peripheral by id.
        if let s = UserDefaults.standard.string(forKey: Self.idKey), let uuid = UUID(uuidString: s),
           let p = central.retrievePeripherals(withIdentifiers: [uuid]).first {
            peripheral = p
            p.delegate = self
            status = "Connecting…"
            central.connect(p)
            return
        }
        status = "Scanning…"
        central.scanForPeripherals(withServices: nil)
    }

    private func flushPending() {
        guard let p = peripheral, let c = writeChar else { return }
        for d in pending { p.writeValue(d, for: c, type: .withoutResponse) }
        pending.removeAll()
    }
}

extension BLEManager: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: ensureConnection()
        case .unauthorized: status = "Bluetooth not allowed"
        case .poweredOff: status = "Bluetooth is off"; connected = false
        default: status = "Bluetooth unavailable"; connected = false
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = advName ?? peripheral.name ?? ""
        guard name.hasPrefix(Self.namePrefix) else { return }
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.idKey)
        status = "Connecting…"
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = "Discovering…"
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connected = false
        status = "Connect failed — retrying"
        central.scanForPeripherals(withServices: nil)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        connected = false
        writeChar = nil
        status = "Disconnected — retrying"
        central.connect(peripheral)   // auto-reconnect
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for s in peripheral.services ?? [] where s.uuid == Self.serviceUUID {
            peripheral.discoverCharacteristics([Self.charUUID], for: s)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for c in service.characteristics ?? [] where c.uuid == Self.charUUID {
            writeChar = c
            connected = true
            status = "Connected"
            flushPending()
        }
    }
}
