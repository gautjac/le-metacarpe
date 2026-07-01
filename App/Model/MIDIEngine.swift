import Foundation
import CoreMIDI
import Combine
#if canImport(MIDINetworkSession)
#endif

/// The CoreMIDI heart of Le Métacarpe.
///
/// It creates a **virtual MIDI source** (`MIDISourceCreate`) so a Mac DAW sees the
/// phone as a MIDI input device, and a **virtual output port + destination fan-out**
/// so anything the app "plays" reaches every MIDI destination on the network. It also
/// flips on **Network MIDI** (AppleMIDI / RTP-MIDI over the local network) so a Mac
/// running *Audio MIDI Setup → MIDI Network Setup* can pair with it, and it exposes a
/// Bluetooth-MIDI pairing entry point (see `BluetoothMIDIPairing`).
///
/// Everything is guarded: on the Simulator, or with no DAW and no destinations, sends
/// are cheap no-ops. The surface, meters and monitor still run so the app is fully
/// demoable. It never crashes for lack of hardware.
@MainActor
public final class MIDIEngine: ObservableObject {

    // MARK: Observable state

    /// True once the CoreMIDI client + virtual source were created successfully.
    @Published public private(set) var isReady = false
    /// True when Network MIDI (AppleMIDI) is advertising this device.
    @Published public private(set) var networkSessionEnabled = false
    /// Number of MIDI destinations we can currently reach (a rough "is a DAW listening").
    @Published public private(set) var destinationCount = 0
    /// A short human note about the transport state, shown in the UI.
    @Published public private(set) var statusLine = "Initialisation…"
    /// A rolling log of the most recent messages sent, newest first.
    @Published public private(set) var recentMessages: [MIDIMessage] = []
    /// A monotonically increasing count of messages sent since launch.
    @Published public private(set) var sentCount = 0

    // MARK: CoreMIDI handles

    private var client = MIDIClientRef()
    private var virtualSource = MIDIEndpointRef()
    private var outputPort = MIDIPortRef()
    private var hasClient = false
    private var hasSource = false
    private var hasPort = false

    private let maxLog = 60

    public init() {}

    // MARK: Lifecycle

    /// Stand up CoreMIDI. Safe to call once; idempotent afterwards.
    public func start() {
        guard !hasClient else { return }
        setupCoreMIDI()
        enableNetworkSession()
        refreshDestinations()
        updateStatus()
    }

    /// Tear down. CoreMIDI objects are process-lived, but we dispose cleanly.
    public func stop() {
        if hasPort { MIDIPortDispose(outputPort); hasPort = false }
        if hasSource { MIDIEndpointDispose(virtualSource); hasSource = false }
        if hasClient { MIDIClientDispose(client); hasClient = false }
        isReady = false
    }

    // MARK: Setup

    private func setupCoreMIDI() {
        // A notify block keeps our destination count fresh as gear comes and goes.
        // CoreMIDI calls it on an arbitrary thread, so hop to the main actor.
        let notifyBlock: MIDINotifyBlock = { [weak self] _ in
            Task { @MainActor in
                self?.refreshDestinations()
                self?.updateStatus()
            }
        }

        var status = MIDIClientCreateWithBlock("Le Métacarpe" as CFString, &client, notifyBlock)
        guard status == noErr else {
            statusLine = "CoreMIDI indisponible (\(status))"
            return
        }
        hasClient = true

        // Virtual source: the phone appears as a MIDI *input* to the Mac. When we
        // "play" a message we push it out of this source with MIDIReceived.
        status = MIDISourceCreate(client, "Le Métacarpe" as CFString, &virtualSource)
        if status == noErr {
            hasSource = true
            // A friendly model/manufacturer so it reads nicely in Audio MIDI Setup.
            MIDIObjectSetStringProperty(virtualSource, kMIDIPropertyManufacturer, "Atelier" as CFString)
            MIDIObjectSetStringProperty(virtualSource, kMIDIPropertyModel, "Métacarpe" as CFString)
        }

        // Output port: for fanning messages out to *every* external destination too,
        // so a hardware synth or IAC bus also hears us, not just the DAW input.
        status = MIDIOutputPortCreate(client, "Sortie" as CFString, &outputPort)
        if status == noErr { hasPort = true }

        isReady = hasSource || hasPort
    }

    private func enableNetworkSession() {
        // MIDINetworkSession lives in CoreMIDI on iOS. Turning it on makes this device
        // discoverable as an AppleMIDI (RTP-MIDI) session in the Mac's MIDI Network Setup.
        let session = MIDINetworkSession.default()
        session.isEnabled = true
        session.connectionPolicy = .anyone
        networkSessionEnabled = session.isEnabled
    }

    // MARK: Destinations

    private func refreshDestinations() {
        destinationCount = MIDIGetNumberOfDestinations()
    }

    private func updateStatus() {
        if !isReady {
            statusLine = "CoreMIDI non prêt"
        } else if destinationCount > 0 {
            statusLine = "Prêt · \(destinationCount) destination\(destinationCount > 1 ? "s" : "")"
        } else if networkSessionEnabled {
            statusLine = "En attente d'un hôte (MIDI réseau actif)"
        } else {
            statusLine = "Prêt · source virtuelle"
        }
    }

    /// Call after a Bluetooth pairing or when returning to foreground.
    public func refresh() {
        refreshDestinations()
        let session = MIDINetworkSession.default()
        networkSessionEnabled = session.isEnabled
        updateStatus()
    }

    // MARK: Sending

    /// Send a Control Change. This is the workhorse the expression controls call.
    public func sendCC(_ controller: Int, value: Int, channel: Int) {
        let msg = MIDIMessage(kind: .controlChange,
                              channel: channel,
                              data1: max(0, min(127, controller)),
                              data2: max(0, min(127, value)))
        send(msg)
    }

    /// Send any message: pushes it out the virtual source *and* to every destination,
    /// and records it in the monitor. With nothing connected this is a safe no-op
    /// aside from the log update.
    public func send(_ message: MIDIMessage) {
        transmit(bytes: message.bytes)
        log(message)
    }

    /// Panic: silence and reset every channel. All-notes-off + reset-controllers on 1…16.
    public func panic() {
        for ch in 1...16 {
            transmit(bytes: MIDIMessage(kind: .allNotesOff, channel: ch, data1: 0, data2: 0).bytes)
            transmit(bytes: MIDIMessage(kind: .resetControllers, channel: ch, data1: 0, data2: 0).bytes)
        }
        // Log just one representative line so the monitor doesn't flood.
        log(MIDIMessage(kind: .allNotesOff, channel: 1, data1: 0, data2: 0))
        log(MIDIMessage(kind: .resetControllers, channel: 1, data1: 0, data2: 0))
    }

    /// Low-level: build a MIDIPacketList and hand it to CoreMIDI. Guarded throughout.
    private func transmit(bytes: [UInt8]) {
        guard hasSource || hasPort, !bytes.isEmpty else { return }

        var packetList = MIDIPacketList()
        let packet = MIDIPacketListInit(&packetList)
        let time = mach_absolute_time()
        _ = bytes.withUnsafeBufferPointer { buf in
            MIDIPacketListAdd(&packetList, 1024, packet, time, buf.count, buf.baseAddress!)
        }

        // 1) Out of our virtual source, so the Mac's "Le Métacarpe" input receives it.
        if hasSource {
            MIDIReceived(virtualSource, &packetList)
        }
        // 2) And to every external destination (IAC, hardware, network peers).
        if hasPort {
            let count = MIDIGetNumberOfDestinations()
            for i in 0..<count {
                let dest = MIDIGetDestination(i)
                if dest != 0 {
                    MIDISend(outputPort, dest, &packetList)
                }
            }
        }
    }

    // MARK: Monitor log

    private func log(_ message: MIDIMessage) {
        recentMessages.insert(message, at: 0)
        if recentMessages.count > maxLog {
            recentMessages.removeLast(recentMessages.count - maxLog)
        }
        sentCount &+= 1
    }

    public func clearLog() {
        recentMessages.removeAll()
    }
}
