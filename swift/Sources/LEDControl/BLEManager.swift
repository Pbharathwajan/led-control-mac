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
    /// Manual command — cancels any running software effect first.
    func send(_ data: Data) {
        stopEffect()
        rawWrite(data)
    }

    private func rawWrite(_ data: Data) {
        if let p = peripheral, let c = writeChar, connected {
            p.writeValue(data, for: c, type: .withoutResponse)
        } else {
            if pending.count < 16 { pending.append(data) }
            ensureConnection()
        }
    }

    // MARK: software effects (host-driven animation)
    @Published private(set) var effectRunning = false
    private var effectTimer: Timer?
    private var effectElapsed = 0.0
    private let effectStep = 0.08   // ~12.5 color updates / second

    /// Smoothly breathe between two colors with the given full-cycle period (seconds).
    /// Endpoints are chosen to stay within the controller's smooth range (it has a coarse
    /// brightness step near full white), and we only write on an actual color change so
    /// redundant packets can't make the strip re-latch (which looked like flicker).
    func startBreathing(from a: (Int, Int, Int), to b: (Int, Int, Int), period: Double) {
        stopEffect()
        rawWrite(LEDProtocol.power(true))
        effectElapsed = 0
        effectRunning = true
        status = "Breathing effect"
        var lastRGB: (r: Int, g: Int, b: Int)? = nil
        let timer = Timer(timeInterval: effectStep, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.effectElapsed += self.effectStep
            // sine-eased 0→1→0, starting at color a
            let phase = (sin(2 * Double.pi * self.effectElapsed / period - Double.pi / 2) + 1) / 2
            let r = Int((Double(a.0) + (Double(b.0) - Double(a.0)) * phase).rounded())
            let g = Int((Double(a.1) + (Double(b.1) - Double(a.1)) * phase).rounded())
            let bl = Int((Double(a.2) + (Double(b.2) - Double(a.2)) * phase).rounded())
            if r != lastRGB?.r || g != lastRGB?.g || bl != lastRGB?.b {
                lastRGB = (r, g, bl)
                self.rawWrite(LEDProtocol.color(r, g, bl))
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        effectTimer = timer
    }

    func stopEffect() {
        if effectTimer != nil { effectTimer?.invalidate(); effectTimer = nil }
        if effectRunning {
            effectRunning = false
            status = connected ? "Connected" : status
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
