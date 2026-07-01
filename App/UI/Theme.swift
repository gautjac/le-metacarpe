import SwiftUI

/// The modular-synth / control-surface look: a dark anodized panel, patch-cable accents
/// (amber, teal, magenta), glowing CC values, and knurled edges. Centralised so every
/// view reads from one identity.
public enum Panel {

    // Panel body — a graphite anodized aluminium feel.
    public static let bg0 = Color(red: 0.055, green: 0.062, blue: 0.078)      // deepest
    public static let bg1 = Color(red: 0.086, green: 0.094, blue: 0.114)      // panel
    public static let bg2 = Color(red: 0.129, green: 0.141, blue: 0.169)      // raised
    public static let bg3 = Color(red: 0.176, green: 0.192, blue: 0.227)      // control

    public static let hairline = Color(red: 0.28, green: 0.30, blue: 0.35)
    public static let engraving = Color(red: 0.45, green: 0.48, blue: 0.55)

    // Signal accents — the patch cables.
    public static let amber = Color(red: 1.0, green: 0.706, blue: 0.259)      // primary glow
    public static let teal = Color(red: 0.259, green: 0.839, blue: 0.784)
    public static let magenta = Color(red: 1.0, green: 0.361, blue: 0.424)
    public static let lime = Color(red: 0.667, green: 0.898, blue: 0.376)

    public static let textPrimary = Color(red: 0.93, green: 0.94, blue: 0.96)
    public static let textDim = Color(red: 0.62, green: 0.65, blue: 0.72)

    /// A distinct cable colour per gesture source, so the surface reads at a glance.
    public static func accent(for source: ControlSource) -> Color {
        switch source {
        case .padX: return amber
        case .padY: return teal
        case .pressure: return magenta
        case .tiltRoll: return lime
        case .tiltPitch: return Color(red: 0.51, green: 0.63, blue: 1.0)
        case .slider: return amber
        case .knob: return teal
        }
    }

    /// The monospaced, engraved-legend font for CC numbers and values.
    public static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// A raised panel surface with a hairline bevel — the recurring container.
struct PanelSurface: ViewModifier {
    var corner: CGFloat = 18
    var fill: Color = Panel.bg1
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Panel.hairline, lineWidth: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.04), lineWidth: 1)
                    .blur(radius: 0.5)
                    .padding(0.5)
            )
    }
}

extension View {
    func panelSurface(corner: CGFloat = 18, fill: Color = Panel.bg1) -> some View {
        modifier(PanelSurface(corner: corner, fill: fill))
    }
}
