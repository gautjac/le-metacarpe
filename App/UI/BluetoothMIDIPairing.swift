import SwiftUI
import CoreAudioKit

/// Wraps `CABTMIDICentralViewController`, Apple's ready-made sheet for discovering and
/// pairing Bluetooth-LE MIDI peripherals (interfaces, synths, controllers). Presenting
/// this is the entire Bluetooth-MIDI pairing story: once a device is paired here it
/// shows up as a CoreMIDI destination automatically, and `MIDIEngine` fans messages to
/// it. Pairing requires a real device — the Simulator has no Bluetooth radio.
struct BluetoothMIDIPairing: UIViewControllerRepresentable {

    func makeUIViewController(context: Context) -> UINavigationController {
        let central = CABTMIDICentralViewController()
        let nav = UINavigationController(rootViewController: central)
        // A "Terminé" button so the sheet is dismissible even though Apple's controller
        // is normally pushed inside a settings navigation stack.
        central.navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: context.coordinator,
            action: #selector(Coordinator.dismiss)
        )
        central.title = "MIDI Bluetooth"
        context.coordinator.nav = nav
        return nav
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(dismissAction: dismissAction) }

    var dismissAction: () -> Void = {}

    final class Coordinator: NSObject {
        weak var nav: UINavigationController?
        let dismissAction: () -> Void
        init(dismissAction: @escaping () -> Void) { self.dismissAction = dismissAction }
        @objc func dismiss() { dismissAction() }
    }
}
