import Foundation

/// A single MIDI channel-voice message, in the small subset Le Métacarpe emits:
/// Control Change, plus the reset/panic messages. Kept `Sendable` and value-typed
/// so it can be logged in the activity monitor and diffed cheaply.
public struct MIDIMessage: Identifiable, Hashable, Sendable {

    public enum Kind: String, Sendable {
        case controlChange = "CC"
        case allNotesOff = "All Notes Off"
        case resetControllers = "Reset CC"
        case pitchBend = "Pitch Bend"
    }

    public let id: UUID
    public let kind: Kind
    /// 1…16 as a musician reads it; the wire form subtracts one.
    public let channel: Int
    /// For CC this is the controller number (0…127); for pitch bend it is unused.
    public let data1: Int
    /// For CC this is the value (0…127); for pitch bend the coarse value.
    public let data2: Int
    public let timestamp: Date

    public init(kind: Kind, channel: Int, data1: Int, data2: Int, timestamp: Date = Date()) {
        self.id = UUID()
        self.kind = kind
        self.channel = channel
        self.data1 = data1
        self.data2 = data2
        self.timestamp = timestamp
    }

    /// The raw status + data bytes for this message on its channel.
    public var bytes: [UInt8] {
        let ch = UInt8(max(0, min(15, channel - 1)))
        switch kind {
        case .controlChange:
            return [0xB0 | ch, UInt8(clamp7(data1)), UInt8(clamp7(data2))]
        case .allNotesOff:
            // CC 123, value 0.
            return [0xB0 | ch, 123, 0]
        case .resetControllers:
            // CC 121, value 0.
            return [0xB0 | ch, 121, 0]
        case .pitchBend:
            let value = max(0, min(16383, (data1 << 7) | data2))
            return [0xE0 | ch, UInt8(value & 0x7F), UInt8((value >> 7) & 0x7F)]
        }
    }

    /// A compact, human-readable line for the activity monitor.
    public var display: String {
        switch kind {
        case .controlChange:
            return "CC \(data1) → \(data2)   ch \(channel)"
        case .allNotesOff:
            return "All Notes Off   ch \(channel)"
        case .resetControllers:
            return "Reset Controllers   ch \(channel)"
        case .pitchBend:
            return "Pitch Bend   ch \(channel)"
        }
    }

    private func clamp7(_ v: Int) -> Int { max(0, min(127, v)) }
}
