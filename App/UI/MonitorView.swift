import SwiftUI

/// The MIDI activity monitor: a live, scrolling readout of the last messages sent, with
/// their raw bytes — so you can see exactly what's leaving the phone. Includes transport
/// status and a panic button, and a hex byte view like a real MIDI monitor.
struct MonitorView: View {
    @ObservedObject var engine: MIDIEngine

    var body: some View {
        NavigationStack {
            ZStack {
                Panel.bg0.ignoresSafeArea()
                VStack(spacing: 0) {
                    statusStrip
                    if engine.recentMessages.isEmpty {
                        emptyState
                    } else {
                        messageList
                    }
                }
            }
            .navigationTitle("Moniteur")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        engine.clearLog()
                    } label: { Image(systemName: "trash") }
                        .disabled(engine.recentMessages.isEmpty)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        engine.panic()
                    } label: {
                        Text("PANIC").font(Panel.mono(12, weight: .heavy))
                            .foregroundStyle(Panel.magenta)
                    }
                }
            }
        }
    }

    private var statusStrip: some View {
        HStack(spacing: 14) {
            stat("État", engine.isReady ? "prêt" : "hors-ligne",
                 engine.isReady ? Panel.lime : Panel.magenta)
            stat("Réseau", engine.networkSessionEnabled ? "actif" : "off",
                 engine.networkSessionEnabled ? Panel.teal : Panel.textDim)
            stat("Dest.", "\(engine.destinationCount)", Panel.amber)
            stat("Envoyés", "\(engine.sentCount)", Panel.textPrimary)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Panel.bg1)
        .overlay(Rectangle().fill(Panel.hairline).frame(height: 1), alignment: .bottom)
    }

    private func stat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(Panel.mono(15, weight: .bold))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Panel.textDim)
        }
        .frame(maxWidth: .infinity)
    }

    private var messageList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(engine.recentMessages) { msg in
                    HStack(spacing: 12) {
                        // Timestamp.
                        Text(msg.timestamp, format: .dateTime.hour().minute().second())
                            .font(Panel.mono(10))
                            .foregroundStyle(Panel.textDim)
                            .frame(width: 66, alignment: .leading)
                        // Kind tag.
                        Text(msg.kind.rawValue)
                            .font(Panel.mono(10, weight: .bold))
                            .foregroundStyle(tagColor(msg.kind))
                            .frame(width: 96, alignment: .leading)
                        // Human line.
                        Text(msg.display)
                            .font(Panel.mono(12))
                            .foregroundStyle(Panel.textPrimary)
                        Spacer()
                        // Raw bytes.
                        Text(hex(msg.bytes))
                            .font(Panel.mono(10))
                            .foregroundStyle(Panel.engraving)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Panel.bg0)
                    Rectangle().fill(Panel.hairline.opacity(0.4)).frame(height: 0.5)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 44))
                .foregroundStyle(Panel.engraving)
            Text("Aucun message encore")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Panel.textDim)
            Text("Joue sur la surface — les messages MIDI apparaîtront ici en direct.")
                .font(.system(size: 13))
                .foregroundStyle(Panel.textDim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
        }
    }

    private func tagColor(_ kind: MIDIMessage.Kind) -> Color {
        switch kind {
        case .controlChange: return Panel.amber
        case .allNotesOff, .resetControllers: return Panel.magenta
        case .pitchBend: return Panel.teal
        }
    }

    private func hex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
