// Sends exact Xbox Bluetooth rumble reports (report 0x03) to a controller connected to this Mac in
// Bluetooth Xbox mode, one at a time, so you can feel which motor each byte drives.
// Buffer: [report ID 0x03, enable bits, left trigger, right trigger, strong motor, weak motor, duration, delay, repeat].
// Enable bits: 0x01 weak, 0x02 strong, 0x04 right trigger, 0x08 left trigger. Strengths are 0 to 100.
// Run: swift tools/xbox-rumble-raw.swift (waits for Return before each test)
import Foundation
import IOKit.hid

let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
IOHIDManagerSetDeviceMatching(manager, [kIOHIDVendorIDKey: 0x045e, kIOHIDTransportKey: "Bluetooth"] as CFDictionary)
IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, let device = devices.first else {
    print("No Microsoft controller connected over Bluetooth. Connect the controller in Xbox mode (Home + Y) first."); exit(1)
}
let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "?"
print("Sending to \(name). Press Return to run each test, then note which motor buzzed.\n")

// On macOS the buffer for a numbered report starts with the report ID, then the 8 body bytes.
let tests: [(String, [UInt8])] = [
    ("1. strong motor only", [0x03, 0x02, 0, 0, 100, 0, 0, 0, 0]),
    ("2. weak motor only", [0x03, 0x01, 0, 0, 0, 100, 0, 0, 0]),
    ("3. both motors (reference)", [0x03, 0x03, 0, 0, 100, 100, 0, 0, 0]),
    ("4. both motors at 30%", [0x03, 0x03, 0, 0, 30, 30, 0, 0, 0]),
    ("5. both motors at 50%", [0x03, 0x03, 0, 0, 50, 50, 0, 0, 0]),
]
for (label, body) in tests {
    print("\n\(label). Press Return to run it.", terminator: " ")
    _ = readLine()
    let report = body
    let result = report.withUnsafeBufferPointer { IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x03, $0.baseAddress!, $0.count) }
    print("\(label): sent \(report.map { String(format: "%02x", $0) }.joined(separator: " ")), result 0x\(String(result, radix: 16))")
    Thread.sleep(forTimeInterval: 1.2)
    let stop: [UInt8] = [0x03, 0x0F, 0, 0, 0, 0, 0, 0, 0]
    _ = stop.withUnsafeBufferPointer { IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x03, $0.baseAddress!, $0.count) }
    print("   Stopped. Which motor buzzed: left, right, both or none?")
}
