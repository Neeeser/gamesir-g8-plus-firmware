import CoreHaptics
import GameController

/// Plays short rumble pulses through the controller's motors, the same path games use.
@MainActor
final class Rumble {
    /// The engine of the pulse that is playing, kept alive until it ends.
    private var active: CHHapticEngine?

    func localities(of c: GCController?) -> Set<GCHapticsLocality> {
        c?.haptics?.supportedLocalities ?? []
    }

    /// Returns nil on success, or a message that says what went wrong.
    /// Each pulse gets a new engine: iOS stops engines when the controller reconnects or the app leaves the
    /// foreground, and a reused stopped engine plays nothing without reporting an error.
    func pulse(_ c: GCController, locality: GCHapticsLocality, strength: Float, seconds: Double = 0.6) -> String? {
        guard let haptics = c.haptics else { return "This controller reports no rumble motors." }
        active?.stop()
        guard let engine = haptics.createEngine(withLocality: locality) else { return "No motor at that position." }
        do {
            try engine.start()
            let event = CHHapticEvent(eventType: .hapticContinuous,
                                      parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
                                                   CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)],
                                      relativeTime: 0, duration: seconds)
            let player = try engine.makePlayer(with: CHHapticPattern(events: [event], parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
            active = engine
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 0.2) { [weak self] in
                guard let self, self.active === engine else { return }
                engine.stop()
                self.active = nil
            }
            return nil
        } catch {
            return "Rumble failed: \(error.localizedDescription)"
        }
    }
}
