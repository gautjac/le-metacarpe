import SwiftUI
import SwiftData

/// The patch library: create, rename, duplicate, delete and activate control layouts.
struct PresetListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Preset.createdAt) private var presets: [Preset]

    @ObservedObject var engine: MIDIEngine
    @ObservedObject var rig: ExpressionRig
    @Binding var activePresetID: PersistentIdentifier?
    var onActivate: (Preset) -> Void

    @State private var editing: Preset? = nil
    @State private var renaming: Preset? = nil
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Panel.bg0.ignoresSafeArea()
                List {
                    ForEach(presets, id: \.persistentModelID) { preset in
                        presetRow(preset)
                            .listRowBackground(Panel.bg1)
                            .listRowSeparatorTint(Panel.hairline)
                    }
                    .onDelete(perform: delete)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Patchs")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        addPreset()
                    } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { preset in
                PresetEditorView(preset: preset)
            }
            .alert("Renommer le patch", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Nom", text: $newName)
                Button("OK") {
                    if let r = renaming { r.name = newName; try? context.save() }
                    renaming = nil
                }
                Button("Annuler", role: .cancel) { renaming = nil }
            }
        }
    }

    private func presetRow(_ preset: Preset) -> some View {
        let isActive = preset.persistentModelID == (activePresetID ?? presets.first?.persistentModelID)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(isActive ? Panel.lime : Panel.hairline)
                    .frame(width: 9, height: 9)
                    .shadow(color: isActive ? Panel.lime.opacity(0.7) : .clear, radius: 4)
                Text(preset.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Panel.textPrimary)
                Spacer()
                Text("\(preset.assignments.count) contrôles")
                    .font(Panel.mono(11))
                    .foregroundStyle(Panel.textDim)
            }
            // A little chip strip previewing the control accents.
            HStack(spacing: 6) {
                ForEach(preset.assignments.sorted { $0.order < $1.order }, id: \.persistentModelID) { a in
                    HStack(spacing: 3) {
                        Circle().fill(Panel.accent(for: a.source)).frame(width: 6, height: 6)
                        Text("CC\(a.cc)")
                            .font(Panel.mono(9))
                            .foregroundStyle(Panel.textDim)
                    }
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(Panel.bg0))
                }
            }

            HStack(spacing: 10) {
                actionButton("Activer", icon: "play.fill", tint: Panel.amber) {
                    onActivate(preset)
                }
                actionButton("Modifier", icon: "slider.horizontal.3", tint: Panel.teal) {
                    editing = preset
                }
                actionButton("Dupliquer", icon: "plus.square.on.square", tint: Panel.textDim) {
                    duplicate(preset)
                }
                actionButton("Renommer", icon: "pencil", tint: Panel.textDim) {
                    newName = preset.name; renaming = preset
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func actionButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .semibold))
                .labelStyle(.iconOnly)
                .foregroundStyle(tint)
                .frame(width: 34, height: 30)
                .background(RoundedRectangle(cornerRadius: 8).fill(Panel.bg2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func addPreset() {
        let p = PresetFactory.defaultPreset()
        p.name = "Nouveau patch"
        context.insert(p)
        try? context.save()
    }

    private func duplicate(_ preset: Preset) {
        let copies = preset.assignments.map {
            ControlAssignment(source: $0.source, name: $0.name, cc: $0.cc,
                              channel: $0.channel, smoothing: $0.smoothing,
                              isInverted: $0.isInverted, order: $0.order)
        }
        let p = Preset(name: preset.name + " copie", assignments: copies)
        context.insert(p)
        try? context.save()
    }

    private func delete(at offsets: IndexSet) {
        for i in offsets { context.delete(presets[i]) }
        try? context.save()
    }
}
