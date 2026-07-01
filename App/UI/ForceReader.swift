import SwiftUI
import UIKit

/// A transparent UIKit touch layer for the XY pad. It owns the touch sequence so it can
/// read the real `UITouch.force` (normalised against `maximumPossibleForce`) alongside
/// the location — something SwiftUI's `DragGesture` can't surface. It reports:
///   • normalised X, Y in 0…1 with the origin at the **bottom-left** (musician-friendly),
///   • pressure 0…1 (0 where force isn't supported, e.g. most iPhones / the Simulator),
///   • an `active` flag that goes false on touch-up so the caller can release its CCs.
struct TouchForcePad: UIViewRepresentable {
    /// (x, y, force, active)
    var onEvent: (Double, Double, Double, Bool) -> Void

    func makeUIView(context: Context) -> PadView {
        let v = PadView()
        v.onEvent = onEvent
        v.backgroundColor = .clear
        v.isMultipleTouchEnabled = false
        return v
    }

    func updateUIView(_ uiView: PadView, context: Context) {
        uiView.onEvent = onEvent
    }

    final class PadView: UIView {
        var onEvent: ((Double, Double, Double, Bool) -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { emit(touches) }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { emit(touches) }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end() }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end() }

        private func emit(_ touches: Set<UITouch>) {
            guard let t = touches.first, bounds.width > 0, bounds.height > 0 else { return }
            let loc = t.location(in: self)
            let nx = Double(min(max(0, loc.x / bounds.width), 1))
            // Flip Y so 0 is the bottom edge.
            let ny = 1 - Double(min(max(0, loc.y / bounds.height), 1))
            var force = 0.0
            if t.maximumPossibleForce > 0 {
                force = Double(min(t.force / t.maximumPossibleForce, 1))
            }
            onEvent?(nx, ny, force, true)
        }

        private func end() {
            onEvent?(0, 0, 0, false)
        }
    }
}
