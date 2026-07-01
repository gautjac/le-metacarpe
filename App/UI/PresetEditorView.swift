import SwiftUI
import SwiftData

/// Edit a patch: rename, and for every control set its CC number, MIDI channel,
/// smoothing and inversion — the "MIDI learn" surface. New sliders/knobs can be added.
struct PresetEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Bindable var preset: Preset

    var body: some View {
        NavigationStack {
            ZStack {
                Panel.bg0.ignoresSafeArea()
                Form {
                    Section {
                        TextField("Nom du patch", text: $preset.name)
                            .foregroundStyle(Panel.textPrimary)
                    }
                    .listRowBackground(Panel.bg1)

                    Section("Gestes") {
                        ForEach(gestureControls, id: \.persistentModelID) { c in
                            ControlEditorRow(control: c)
                        }
                    }
                    .listRowBackground(Panel.bg1)

                    Section {
                        ForEach(preset.sliders, id: \.persistentModelID) { c in
                            ControlEditorRow(control: c, deletable: true) { delete(c) }
                        }
                    } header: {
                        HStack {
                            Text("Curseurs")
                            Spacer()
                            Button {
                                add(.slider, name: "Curseur", cc: nextCC())
                            } label: { Image(systemName: "plus.circle.fill") }
                        }
                    }
                    .listRowBackground(Panel.bg1)

                    Section {
                        ForEach(preset.knobs, id: \.persistentModelID) { c in
                            ControlEditorRow(control: c, deletable: true) { delete(c) }
                        }
                    } header: {
                        HStack {
                            Text("Boutons")
                            Spacer()
                            Button {
                                add(.knob, name: "Bouton", cc: nextCC())
                            } label: { Image(systemName: "plus.circle.fill") }
                        }
                    }
                    .listRowBackground(Panel.bg1)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Modifier le patch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Terminé") { try? context.save(); dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var gestureControls: [ControlAssignment] {
        let order: [ControlSource] = [.padX, .padY, .pressure, .tiltRoll, .tiltPitch]
        return order.compactMap { src in preset.assignments.first { $0.source == src } }
    }

    private func add(_ source: ControlSource, name: String, cc: Int) {
        let maxOrder = preset.assignments.map(\.order).max() ?? 0
        let index = (source == .slider ? preset.sliders.count : preset.knobs.count) + 1
        let c = ControlAssignment(source: source, name: "\(name) \(index)", cc: cc,
                                  channel: 1, order: maxOrder + 1)
        preset.assignments.append(c)
        try? context.save()
    }

    private func delete(_ control: ControlAssignment) {
        preset.assignments.removeAll { $0.persistentModelID == control.persistentModelID }
        context.delete(control)
        try? context.save()
    }

    private func nextCC() -> Int {
        let used = Set(preset.assignments.map(\.cc))
        for candidate in 20...119 where !used.contains(candidate) { return candidate }
        return 20
    }
}

/// One editable control: name, CC, channel, smoothing, invert.
private struct ControlEditorRow: View {
    @Bindable var control: ControlAssignment
    var deletable: Bool = false
    var onDelete: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: control.source.glyph)
                    .foregroundStyle(Panel.accent(for: control.source))
                    .frame(width: 22)
                if deletable {
                    TextField("Nom", text: $control.name)
                        .font(.system(size: 15, weight: .semibold))
                } else {
                    Text(control.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Panel.textPrimary)
                }
                Spacer()
                Text(control.source.label)
                    .font(Panel.mono(10))
                    .foregroundStyle(Panel.textDim)
                if deletable, let onDelete {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Panel.magenta)
                }
            }

            HStack(spacing: 16) {
                Stepper(value: $control.cc, in: 0...127) {
                    HStack(spacing: 4) {
                        Text("CC").font(Panel.mono(11)).foregroundStyle(Panel.textDim)
                        Text("\(control.cc)").font(Panel.mono(13, weight: .bold)).foregroundStyle(Panel.amber)
                    }
                }
                Stepper(value: $control.channel, in: 1...16) {
                    HStack(spacing: 4) {
                        Text("ch").font(Panel.mono(11)).foregroundStyle(Panel.textDim)
                        Text("\(control.channel)").font(Panel.mono(13, weight: .bold)).foregroundStyle(Panel.teal)
                    }
                }
            }

            HStack {
                Text("Lissage")
                    .font(.system(size: 12))
                    .foregroundStyle(Panel.textDim)
                Slider(value: $control.smoothing, in: 0...1)
                    .tint(Panel.accent(for: control.source))
                Text(String(format: "%.0f%%", control.smoothing * 100))
                    .font(Panel.mono(11))
                    .foregroundStyle(Panel.textDim)
                    .frame(width: 44, alignment: .trailing)
            }

            Toggle(isOn: $control.isInverted) {
                Text("Inverser")
                    .font(.system(size: 12))
                    .foregroundStyle(Panel.textDim)
            }
            .tint(Panel.accent(for: control.source))
        }
        .padding(.vertical, 4)
    }
}
