import SwiftUI
import SwiftData

@main
struct LeMetacarpeApp: App {
    /// One SwiftData container for presets + assignments, on-device.
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Preset.self, ControlAssignment.self)
        } catch {
            // A last-ditch in-memory store so the app still opens if the on-disk store
            // can't be created — the surface never dies for want of persistence.
            let config = ModelConfiguration(isStoredInMemoryOnly: true)
            // swiftlint:disable:next force_try
            container = try! ModelContainer(for: Preset.self, ControlAssignment.self, configurations: config)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .tint(Panel.amber)
        }
        .modelContainer(container)
    }
}
