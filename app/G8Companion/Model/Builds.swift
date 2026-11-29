import Foundation

/// Firmware builds this project has flashed, in the order they were tested. The controller cannot report
/// which one it runs (every build shows firmware revision 02.14), so the person picks it after a flash.
enum Builds {
    static let known = ["Official 2.20", "v9", "Smoothing off", "Paddles"]
}

/// How the controller is connected, worked out from the name iOS and macOS give it in each mode.
enum Connection {
    static func of(name: String) -> String {
        let n = name.lowercased()
        if n.contains("360") || n.contains("wired") { return "USB" }
        if n.contains("wireless") || n.contains("elite") || n.contains("dualshock") || n.contains("pro controller") { return "Bluetooth" }
        return "unknown"
    }
}
