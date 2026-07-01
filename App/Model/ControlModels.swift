import Foundation
import SwiftData

/// Which physical/expression gesture drives a control.
public enum ControlSource: String, Codable, CaseIterable, Sendable {
    case padX          // XY pad horizontal
    case padY          // XY pad vertical
    case pressure      // UITouch.force on the pad
    case tiltRoll      // CoreMotion roll (tilt left/right)
    case tiltPitch     // CoreMotion pitch (tilt toward/away)
    case slider        // an on-screen assignable fader
    case knob          // an on-screen assignable knob

    public var label: String {
        switch self {
        case .padX: return "Pad · X"
        case .padY: return "Pad · Y"
        case .pressure: return "Pression"
        case .tiltRoll: return "Inclinaison · roulis"
        case .tiltPitch: return "Inclinaison · tangage"
        case .slider: return "Curseur"
        case .knob: return "Bouton"
        }
    }

    public var glyph: String {
        switch self {
        case .padX: return "arrow.left.and.right"
        case .padY: return "arrow.up.and.down"
        case .pressure: return "hand.point.up.braille.fill"
        case .tiltRoll: return "gyroscope"
        case .tiltPitch: return "arrow.up.and.down.and.arrow.left.and.right"
        case .slider: return "slider.horizontal.3"
        case .knob: return "dial.medium.fill"
        }
    }
}

/// One assignable control: a source gesture mapped to a MIDI CC number + channel,
/// with a smoothing amount. This is the unit the user "MIDI-learns".
@Model
public final class ControlAssignment {
    /// Stored raw so SwiftData persists a stable string; exposed via `source`.
    public var sourceRaw: String
    public var name: String
    public var cc: Int
    public var channel: Int
    /// 0 = raw/snappy, 1 = heavily smoothed. Applied as a one-pole filter.
    public var smoothing: Double
    public var isInverted: Bool
    /// Ordering within a preset.
    public var order: Int

    public var source: ControlSource {
        get { ControlSource(rawValue: sourceRaw) ?? .knob }
        set { sourceRaw = newValue.rawValue }
    }

    public init(source: ControlSource,
                name: String,
                cc: Int,
                channel: Int = 1,
                smoothing: Double = 0.2,
                isInverted: Bool = false,
                order: Int = 0) {
        self.sourceRaw = source.rawValue
        self.name = name
        self.cc = cc
        self.channel = channel
        self.smoothing = smoothing
        self.isInverted = isInverted
        self.order = order
    }
}

/// A named layout of control assignments — a performance patch.
@Model
public final class Preset {
    public var name: String
    public var createdAt: Date
    /// Cascade-delete the assignments with the preset.
    @Relationship(deleteRule: .cascade)
    public var assignments: [ControlAssignment]

    public init(name: String, createdAt: Date = Date(), assignments: [ControlAssignment] = []) {
        self.name = name
        self.createdAt = createdAt
        self.assignments = assignments
    }

    /// Look up the assignment for a given gesture source (first match by order).
    public func assignment(for source: ControlSource) -> ControlAssignment? {
        assignments.filter { $0.source == source }.sorted { $0.order < $1.order }.first
    }

    /// Just the on-screen sliders, in order.
    public var sliders: [ControlAssignment] {
        assignments.filter { $0.source == .slider }.sorted { $0.order < $1.order }
    }

    /// Just the on-screen knobs, in order.
    public var knobs: [ControlAssignment] {
        assignments.filter { $0.source == .knob }.sorted { $0.order < $1.order }
    }
}

public enum PresetFactory {
    /// The default patch shipped on first launch: a full expression rig.
    /// XY pad → CC 1/74 (mod + cutoff), pressure → CC 11 (expression),
    /// tilt → CC 71/91 (resonance + reverb), plus two sliders and two knobs.
    public static func defaultPreset() -> Preset {
        let a: [ControlAssignment] = [
            ControlAssignment(source: .padX, name: "Modulation", cc: 1, channel: 1, smoothing: 0.15, order: 0),
            ControlAssignment(source: .padY, name: "Cutoff", cc: 74, channel: 1, smoothing: 0.15, order: 1),
            ControlAssignment(source: .pressure, name: "Expression", cc: 11, channel: 1, smoothing: 0.25, order: 2),
            ControlAssignment(source: .tiltRoll, name: "Résonance", cc: 71, channel: 1, smoothing: 0.4, order: 3),
            ControlAssignment(source: .tiltPitch, name: "Réverb", cc: 91, channel: 1, smoothing: 0.4, order: 4),
            ControlAssignment(source: .slider, name: "Volume", cc: 7, channel: 1, smoothing: 0.1, order: 5),
            ControlAssignment(source: .slider, name: "Pan", cc: 10, channel: 1, smoothing: 0.1, order: 6),
            ControlAssignment(source: .knob, name: "Attaque", cc: 73, channel: 1, smoothing: 0.1, order: 7),
            ControlAssignment(source: .knob, name: "Relâche", cc: 72, channel: 1, smoothing: 0.1, order: 8),
        ]
        return Preset(name: "Rig complet", assignments: a)
    }
}
