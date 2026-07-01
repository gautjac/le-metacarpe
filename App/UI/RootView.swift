import SwiftUI
import SwiftData
import UIKit

/// Owns the shared engine + motion + rig, seeds a default preset on first run, and hosts
/// the three faces of the instrument: Surface (perform), Presets (layouts), Moniteur.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Preset.createdAt) private var presets: [Preset]

    @StateObject private var engine = MIDIEngine()
    @StateObject private var motion = MotionProvider()
    @StateObject private var rigHolder = RigHolder()

    @State private var activePresetID: PersistentIdentifier? = nil
    @State private var selectedTab = 0

    private var activePreset: Preset? {
        if let id = activePresetID, let p = presets.first(where: { $0.persistentModelID == id }) {
            return p
        }
        return presets.first
    }

    var body: some View {
        ZStack {
            Panel.bg0.ignoresSafeArea()

            TabView(selection: $selectedTab) {
                SurfaceView(engine: engine, motion: motion, rig: rigHolder.rig,
                            preset: activePreset)
                    .tag(0)
                    .tabItem { Label("Surface", systemImage: "square.grid.2x2.fill") }

                PresetListView(engine: engine, rig: rigHolder.rig,
                               activePresetID: $activePresetID,
                               onActivate: activate)
                    .tag(1)
                    .tabItem { Label("Patchs", systemImage: "square.stack.3d.up.fill") }

                MonitorView(engine: engine)
                    .tag(2)
                    .tabItem { Label("Moniteur", systemImage: "waveform.path.ecg") }
            }
        }
        .task {
            rigHolder.attach(engine: engine)
            engine.start()
            motion.start()
            seedIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                engine.refresh()
                motion.start()
            case .background:
                motion.stop()
            default:
                break
            }
        }
        .onChange(of: activePreset?.persistentModelID) { _, _ in
            rigHolder.rig.reset()
        }
    }

    private func seedIfNeeded() {
        guard presets.isEmpty else {
            if activePresetID == nil { activePresetID = presets.first?.persistentModelID }
            return
        }
        let preset = PresetFactory.defaultPreset()
        context.insert(preset)
        try? context.save()
        activePresetID = preset.persistentModelID
    }

    private func activate(_ preset: Preset) {
        activePresetID = preset.persistentModelID
        rigHolder.rig.reset()
        selectedTab = 0
    }
}

/// Holds the single `ExpressionRig` as a `@StateObject`-friendly object and wires its
/// engine reference once the engine exists.
@MainActor
final class RigHolder: ObservableObject {
    let rig = ExpressionRig()
    func attach(engine: MIDIEngine) { rig.engine = engine }
}
