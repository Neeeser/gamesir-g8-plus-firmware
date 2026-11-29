import Foundation

/// Picks one name for an input element from the set of names (aliases) Apple's framework gives it.
enum InputNaming {
    static let pads = ["Left Thumbstick", "Right Thumbstick", "Direction Pad"]

    /// Name for a two-axis element: a stick or the D-pad.
    static func padName(aliases: Set<String>, localizedName: String?) -> String {
        // A stick's element also carries its click's name ("Left Thumbstick Button"), so the stick name wins here.
        for pad in pads where aliases.contains(pad) { return pad }
        if let known = aliases.first(where: { InputName.known.contains($0) }) { return known }
        return localizedName ?? aliases.sorted().first ?? "?"
    }

    /// Name for a button or trigger.
    static func buttonName(aliases: Set<String>, localizedName: String?) -> String {
        if let known = aliases.first(where: { InputName.known.contains($0) }) { return known }
        // A button named only after its stick is that stick's click (seen over USB).
        for stick in ["Left Thumbstick", "Right Thumbstick"] where aliases.contains(stick) { return stick + " Button" }
        return localizedName ?? aliases.sorted().first ?? "?"
    }
}

/// Input names the app knows how to place. Strings match Apple's GCInput names.
enum InputName {
    static let face = ["Button A", "Button B", "Button X", "Button Y"]
    static let shoulders = ["Left Shoulder", "Right Shoulder", "Left Trigger", "Right Trigger"]
    static let sticks = ["Left Thumbstick Button", "Right Thumbstick Button"]
    static let system = ["Button Menu", "Button Options", "Button Home", "Button Share"]
    static let paddles = ["Paddle 1", "Paddle 2", "Paddle 3", "Paddle 4"]
    static let dpad = ["Direction Pad Up", "Direction Pad Down", "Direction Pad Left", "Direction Pad Right"]
    static let ordered = face + shoulders + sticks + system + paddles + dpad
    static let known = Set(ordered)
}
