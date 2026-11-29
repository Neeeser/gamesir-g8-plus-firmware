import CoreBluetooth
import Foundation
import Observation

/// Looks for the controller's Bluetooth LE side and lists its services and readable values.
/// It connects and reads only: it writes nothing and subscribes to nothing, so it cannot change the controller.
@MainActor @Observable
final class ServiceCheck: NSObject {
    struct Service: Identifiable {
        let id: String
        var characteristics: [String] = []
    }

    static let update = CBUUID(string: "FF10")       // firmware update service
    static let vendor = CBUUID(string: "8650")       // GameSir's second service, purpose unknown
    static let deviceInfo = CBUUID(string: "180A")
    static let names: [CBUUID: String] = [update: "Firmware update (FF10)", vendor: "GameSir service (8650)",
                                          deviceInfo: "Device information (180A)", CBUUID(string: "1812"): "HID (1812)"]

    private(set) var status = "Not started"
    private(set) var running = false
    private(set) var deviceName: String?
    private(set) var services: [Service] = []
    private(set) var log: [String] = []

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var pendingReads = 0
    @ObservationIgnored private var timeout: Task<Void, Never>?

    func start() {
        stop()
        running = true
        services = []; log = []; deviceName = nil
        status = "Looking for the controller"
        central = CBCentralManager(delegate: self, queue: .main)
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard let self, self.running else { return }
            self.finish(self.services.isEmpty ? "Not found. The controller's Bluetooth LE side did not answer within 20 seconds." : "Done")
        }
    }

    func stop() {
        timeout?.cancel()
        central?.stopScan()
        if let p = peripheral { central?.cancelPeripheralConnection(p) }
        peripheral = nil
        central = nil
        running = false
    }

    private func finish(_ text: String) {
        status = text
        stop()
    }

    private func note(_ s: String) { log.append(s) }

    private func isController(_ name: String?) -> Bool { name?.hasPrefix("GameSir-G8") == true }
}

extension ServiceCheck: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ c: CBCentralManager) {
        MainActor.assumeIsolated {
            guard c.state == .poweredOn else {
                if c.state == .unauthorized { finish("Bluetooth permission is off for this app. Turn it on in Settings.") }
                else if c.state == .poweredOff { finish("Bluetooth is off.") }
                return
            }
            // A controller already connected to this device does not advertise, so ask the system for it first.
            let known = c.retrieveConnectedPeripherals(withServices: [Self.update, Self.vendor, Self.deviceInfo, CBUUID(string: "1812")])
            note("Connected devices with a matching service: \(known.map { $0.name ?? "?" }.joined(separator: ", "))")
            // Only a GameSir device counts: other connected devices (a Mac, headphones) can share these services.
            if let p = known.first(where: { isController($0.name) }) {
                connect(p, how: "already connected")
            } else {
                status = "Scanning for a GameSir device"
                c.scanForPeripherals(withServices: nil)
            }
        }
    }

    nonisolated func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String: Any], rssi: NSNumber) {
        MainActor.assumeIsolated {
            guard isController(p.name) else { return }
            c.stopScan()
            connect(p, how: "found by scanning, signal \(rssi) dBm")
        }
    }

    private func connect(_ p: CBPeripheral, how: String) {
        peripheral = p
        deviceName = p.name
        note("Using \(p.name ?? "?") (\(how))")
        status = "Connecting"
        p.delegate = self
        central?.connect(p)
    }

    nonisolated func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        MainActor.assumeIsolated {
            status = "Reading services"
            p.discoverServices(nil)
        }
    }

    nonisolated func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated { finish("Could not connect: \(error?.localizedDescription ?? "unknown error")") }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            let list = p.services ?? []
            if list.isEmpty { finish("Connected, but the controller listed no services."); return }
            services = list.map { Service(id: Self.names[$0.uuid] ?? $0.uuid.uuidString) }
            for s in list { p.discoverCharacteristics(nil, for: s) }
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        MainActor.assumeIsolated {
            let name = Self.names[service.uuid] ?? service.uuid.uuidString
            guard let i = services.firstIndex(where: { $0.id == name }) else { return }
            for ch in service.characteristics ?? [] {
                var flags: [String] = []
                if ch.properties.contains(.read) { flags.append("read") }
                if ch.properties.contains(.write) { flags.append("write") }
                if ch.properties.contains(.writeWithoutResponse) { flags.append("write without response") }
                if ch.properties.contains(.notify) { flags.append("notify") }
                if ch.properties.contains(.indicate) { flags.append("indicate") }
                services[i].characteristics.append("\(ch.uuid.uuidString): \(flags.joined(separator: ", "))")
                if ch.properties.contains(.read) {
                    pendingReads += 1
                    p.readValue(for: ch)
                }
            }
            if pendingReads == 0 && services.allSatisfy({ !$0.characteristics.isEmpty }) { finish("Done") }
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didUpdateValueFor ch: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            pendingReads -= 1
            if let v = ch.value {
                let text = String(data: v, encoding: .utf8).flatMap { $0.allSatisfy { $0.isASCII && !$0.isNewline } ? $0 : nil }
                note("\(ch.uuid.uuidString) = \(text.map { "\"\($0)\"" } ?? v.map { String(format: "%02x", $0) }.joined())")
            } else if let error {
                note("\(ch.uuid.uuidString) could not be read: \(error.localizedDescription)")
            }
            if pendingReads <= 0 { finish("Done") }
        }
    }
}
