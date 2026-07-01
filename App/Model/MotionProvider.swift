import Foundation
import CoreMotion
import Combine

/// Streams device attitude (roll & pitch) from CoreMotion and normalises each axis
/// to 0…1 so it can drive a MIDI CC. On the Simulator — where no device-motion is
/// available — it simply reports "unavailable" and stays at rest; the rest of the app
/// keeps working, so the surface is still demoable.
@MainActor
public final class MotionProvider: ObservableObject {

    /// Roll (tilting left/right), normalised 0…1 around level.
    @Published public private(set) var roll: Double = 0.5
    /// Pitch (tilting toward/away), normalised 0…1 around level.
    @Published public private(set) var pitch: Double = 0.5
    /// Whether device motion is actually being delivered.
    @Published public private(set) var isAvailable = false
    @Published public private(set) var isRunning = false

    private let manager = CMMotionManager()

    public init() {
        isAvailable = manager.isDeviceMotionAvailable
    }

    public func start() {
        guard manager.isDeviceMotionAvailable, !isRunning else {
            isAvailable = manager.isDeviceMotionAvailable
            return
        }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let a = motion.attitude
            // Roll & pitch are in radians roughly -π…π and -π/2…π/2. Map a comfortable
            // ±60° (±1.047 rad) performance range onto 0…1 and clamp.
            let range = 1.047
            self.roll = Self.normalize(a.roll, range: range)
            self.pitch = Self.normalize(a.pitch, range: range)
        }
        isRunning = true
        isAvailable = true
    }

    public func stop() {
        guard isRunning else { return }
        manager.stopDeviceMotionUpdates()
        isRunning = false
    }

    private static func normalize(_ value: Double, range: Double) -> Double {
        let clamped = max(-range, min(range, value))
        return (clamped + range) / (2 * range)
    }
}
