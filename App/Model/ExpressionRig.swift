import Foundation
import Combine

/// The live performance brain. It holds the current normalised value (0…1) for every
/// control in the active preset, applies per-control one-pole smoothing, converts to a
/// 0…127 CC value, and — only when the CC value actually changes — asks the engine to
/// send it. That change-gating keeps the MIDI stream tight instead of flooding.
///
/// Motion (tilt) is pulled on a 60 Hz display-linked tick; pad, pressure, sliders and
/// knobs are pushed in from the UI as the user performs.
@MainActor
public final class ExpressionRig: ObservableObject {

    /// Smoothed 0…1 value per control source (only one control per source is "live"
    /// on the surface at a time, keyed by source; sliders/knobs key by object id).
    @Published public private(set) var liveValues: [String: Double] = [:]

    /// Wired up once at launch by the root view. Sends are guarded on this being set.
    public weak var engine: MIDIEngine?

    /// The last integer CC value we actually transmitted, per key — used to gate sends.
    private var lastSent: [String: Int] = [:]
    /// The smoothed continuous state per key, so smoothing is stateful across ticks.
    private var smoothed: [String: Double] = [:]

    public init() {}

    /// A stable key for a control. Sliders/knobs are unique per assignment; gesture
    /// sources (pad, pressure, tilt) are unique per source.
    public func key(for control: ControlAssignment) -> String {
        switch control.source {
        case .slider, .knob:
            return "\(control.source.rawValue)#\(control.cc)#\(control.channel)#\(control.order)"
        default:
            return control.source.rawValue
        }
    }

    /// Read the latest smoothed 0…1 value for a control (for meters), 0 if none yet.
    public func value(for control: ControlAssignment) -> Double {
        liveValues[key(for: control)] ?? 0
    }

    /// Feed a fresh raw 0…1 reading for a control, apply smoothing, and emit CC if the
    /// resulting 7-bit value changed. `raw` is pre-inversion; inversion is applied here.
    public func update(_ control: ControlAssignment, raw: Double) {
        let k = key(for: control)
        let oriented = control.isInverted ? (1 - raw) : raw
        let clamped = max(0, min(1, oriented))

        // One-pole smoothing: higher `smoothing` → slower follow. Map 0…1 smoothing to
        // a filter coefficient. 0 → pass-through (alpha 1), 1 → very slow (alpha ~0.04).
        let alpha = 1.0 - (control.smoothing * 0.96)
        let prev = smoothed[k] ?? clamped
        let next = prev + alpha * (clamped - prev)
        smoothed[k] = next
        liveValues[k] = next

        let ccValue = Int((next * 127).rounded())
        if lastSent[k] != ccValue {
            lastSent[k] = ccValue
            engine?.sendCC(control.cc, value: ccValue, channel: control.channel)
        }
    }

    /// Reset all cached state (e.g. when switching presets).
    public func reset() {
        liveValues.removeAll()
        lastSent.removeAll()
        smoothed.removeAll()
    }

    /// Push the current smoothed value of every control out once, regardless of change
    /// gating — handy right after loading a preset so the DAW sees an initial snapshot.
    public func flush(_ controls: [ControlAssignment]) {
        for c in controls {
            let k = key(for: c)
            let v = smoothed[k] ?? value(for: c)
            let ccValue = Int((v * 127).rounded())
            lastSent[k] = ccValue
            engine?.sendCC(c.cc, value: ccValue, channel: c.channel)
        }
    }
}
