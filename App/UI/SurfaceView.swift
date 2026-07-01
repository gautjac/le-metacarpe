import SwiftUI

/// The performance surface — the instrument itself. XY pad (X→CC, Y→CC), finger
/// pressure→CC, and live tilt meters, plus the preset's assignable sliders and knobs.
/// A status header shows the CoreMIDI transport, and a panic button resets everything.
///
/// A 60 Hz display-linked tick pulls tilt from CoreMotion into the rig, so tilt sends
/// even when the finger is off the pad. All controls glow with their patch-cable accent.
struct SurfaceView: View {
    @ObservedObject var engine: MIDIEngine
    @ObservedObject var motion: MotionProvider
    @ObservedObject var rig: ExpressionRig
    let preset: Preset?

    // Local slider/knob values (0…1), keyed by the rig's control key.
    @State private var sliderValues: [String: Double] = [:]
    @State private var knobValues: [String: Double] = [:]
    @State private var showBluetooth = false

    // The display-linked motion pump.
    @State private var motionTimer: Timer? = nil

    private var padX: ControlAssignment? { preset?.assignment(for: .padX) }
    private var padY: ControlAssignment? { preset?.assignment(for: .padY) }
    private var pressureCtl: ControlAssignment? { preset?.assignment(for: .pressure) }
    private var tiltRoll: ControlAssignment? { preset?.assignment(for: .tiltRoll) }
    private var tiltPitch: ControlAssignment? { preset?.assignment(for: .tiltPitch) }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 480
            ScrollView {
                VStack(spacing: 16) {
                    header

                    // The XY pad — signature control.
                    xyPadSection
                        .frame(height: compact ? 300 : 340)

                    // Tilt + pressure meters row.
                    expressionMeters

                    // Assignable sliders & knobs.
                    if let preset {
                        if !preset.sliders.isEmpty { faderBank(preset.sliders) }
                        if !preset.knobs.isEmpty { knobBank(preset.knobs) }
                    }

                    Color.clear.frame(height: 8)
                }
                .padding(16)
            }
        }
        .background(Panel.bg0.ignoresSafeArea())
        .onAppear { startMotionPump() }
        .onDisappear { motionTimer?.invalidate(); motionTimer = nil }
        .sheet(isPresented: $showBluetooth) {
            BluetoothMIDIPairing(dismissAction: {
                showBluetooth = false
                engine.refresh()
            })
            .ignoresSafeArea()
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LE MÉTACARPE")
                        .font(Panel.mono(15, weight: .heavy))
                        .foregroundStyle(Panel.textPrimary)
                        .tracking(2)
                    Text(preset?.name ?? "Aucun patch")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Panel.amber)
                }
                Spacer()
                statusPill
            }

            HStack(spacing: 10) {
                transportBadge(
                    icon: "network",
                    label: "Réseau",
                    on: engine.networkSessionEnabled,
                    accent: Panel.teal
                )
                transportBadge(
                    icon: "point.3.connected.trianglepath.dotted",
                    label: "\(engine.destinationCount) dest.",
                    on: engine.destinationCount > 0,
                    accent: Panel.amber
                )
                Button {
                    showBluetooth = true
                } label: {
                    Label("Bluetooth", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Panel.textPrimary)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                }
                .background(Capsule().fill(Panel.bg2))
                .overlay(Capsule().strokeBorder(Panel.hairline, lineWidth: 1))

                Spacer()

                Button {
                    engine.panic()
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                } label: {
                    Text("PANIC")
                        .font(Panel.mono(12, weight: .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(Panel.magenta))
                        .shadow(color: Panel.magenta.opacity(0.5), radius: 6)
                }
            }
        }
        .padding(14)
        .panelSurface()
    }

    private var statusPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(engine.isReady ? Panel.lime : Panel.magenta)
                .frame(width: 8, height: 8)
                .shadow(color: (engine.isReady ? Panel.lime : Panel.magenta).opacity(0.8), radius: 4)
            Text(engine.statusLine)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Panel.textDim)
                .lineLimit(1)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(Panel.bg0))
    }

    private func transportBadge(icon: String, label: String, on: Bool, accent: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
            Text(label)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(on ? accent : Panel.textDim)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Capsule().fill(Panel.bg2))
        .overlay(Capsule().strokeBorder(on ? accent.opacity(0.5) : Panel.hairline, lineWidth: 1))
    }

    // MARK: XY pad

    private var xyPadSection: some View {
        VStack(spacing: 8) {
            HStack {
                legend(padX, fallback: "X", accent: Panel.amber)
                Spacer()
                legend(padY, fallback: "Y", accent: Panel.teal)
                Spacer()
                legend(pressureCtl, fallback: "Pression", accent: Panel.magenta)
            }
            XYPad(
                xAccent: Panel.amber,
                yAccent: Panel.teal,
                pressureAccent: Panel.magenta,
                onChange: { x, y, p in
                    if let padX { rig.update(padX, raw: x) }
                    if let padY { rig.update(padY, raw: y) }
                    if let pressureCtl { rig.update(pressureCtl, raw: p) }
                },
                onRelease: {
                    if let pressureCtl { rig.update(pressureCtl, raw: 0) }
                }
            )
        }
        .padding(12)
        .panelSurface()
    }

    private func legend(_ ctl: ControlAssignment?, fallback: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(ctl?.name ?? fallback)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
            if let ctl {
                Text("CC \(ctl.cc) · ch \(ctl.channel)")
                    .font(Panel.mono(10))
                    .foregroundStyle(Panel.textDim)
            }
        }
    }

    // MARK: Expression meters (tilt + pressure)

    private var expressionMeters: some View {
        VStack(spacing: 12) {
            HStack {
                Text("EXPRESSION")
                    .font(Panel.mono(11, weight: .bold))
                    .foregroundStyle(Panel.engraving)
                    .tracking(2)
                Spacer()
                if !motion.isAvailable {
                    Text("inclinaison indisponible")
                        .font(.system(size: 10))
                        .foregroundStyle(Panel.textDim)
                }
            }
            if let tiltRoll {
                ValueMeter(value: rig.value(for: tiltRoll),
                           accent: Panel.accent(for: .tiltRoll),
                           label: "\(tiltRoll.name) · inclinaison roulis",
                           ccText: ccMeterText(tiltRoll))
            }
            if let tiltPitch {
                ValueMeter(value: rig.value(for: tiltPitch),
                           accent: Panel.accent(for: .tiltPitch),
                           label: "\(tiltPitch.name) · inclinaison tangage",
                           ccText: ccMeterText(tiltPitch))
            }
            if let pressureCtl {
                ValueMeter(value: rig.value(for: pressureCtl),
                           accent: Panel.magenta,
                           label: "\(pressureCtl.name) · pression",
                           ccText: ccMeterText(pressureCtl))
            }
        }
        .padding(14)
        .panelSurface()
    }

    // MARK: Faders & knobs

    private func faderBank(_ faders: [ControlAssignment]) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("CURSEURS")
                    .font(Panel.mono(11, weight: .bold))
                    .foregroundStyle(Panel.engraving).tracking(2)
                Spacer()
            }
            HStack(alignment: .top, spacing: 18) {
                ForEach(faders, id: \.persistentModelID) { f in
                    let key = rig.key(for: f)
                    Fader(
                        value: bindingFor(f, key: key),
                        accent: Panel.accent(for: .slider),
                        label: f.name,
                        ccText: "CC \(f.cc) · \(Int((sliderValues[key] ?? 0) * 127))"
                    )
                    .frame(height: 170)
                }
            }
        }
        .padding(14)
        .panelSurface()
    }

    private func knobBank(_ knobs: [ControlAssignment]) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("BOUTONS")
                    .font(Panel.mono(11, weight: .bold))
                    .foregroundStyle(Panel.engraving).tracking(2)
                Spacer()
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 16)], spacing: 16) {
                ForEach(knobs, id: \.persistentModelID) { k in
                    let key = rig.key(for: k)
                    KnurledKnob(
                        value: bindingFor(k, key: key),
                        accent: Panel.accent(for: .knob),
                        label: k.name,
                        ccText: "CC \(k.cc) · \(Int((knobValues[key] ?? 0) * 127))"
                    )
                }
            }
        }
        .padding(14)
        .panelSurface()
    }

    /// A binding that updates the local store *and* pushes the value through the rig.
    private func bindingFor(_ control: ControlAssignment, key: String) -> Binding<Double> {
        Binding(
            get: {
                switch control.source {
                case .slider: return sliderValues[key] ?? 0
                case .knob: return knobValues[key] ?? 0
                default: return rig.value(for: control)
                }
            },
            set: { newValue in
                switch control.source {
                case .slider: sliderValues[key] = newValue
                case .knob: knobValues[key] = newValue
                default: break
                }
                rig.update(control, raw: newValue)
            }
        )
    }

    private func ccMeterText(_ ctl: ControlAssignment) -> String {
        "CC \(ctl.cc) · \(Int((rig.value(for: ctl) * 127).rounded()))"
    }

    // MARK: Motion pump

    private func startMotionPump() {
        motionTimer?.invalidate()
        // 60 Hz pull of the latest tilt into the rig.
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { _ in
            Task { @MainActor in
                if let tiltRoll { rig.update(tiltRoll, raw: motion.roll) }
                if let tiltPitch { rig.update(tiltPitch, raw: motion.pitch) }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        motionTimer = t
    }
}
