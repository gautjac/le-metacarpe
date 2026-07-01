import SwiftUI

// MARK: - Value meter

/// A thin glowing meter that shows a control's live 0…1 value and its CC value.
struct ValueMeter: View {
    var value: Double
    var accent: Color
    var label: String
    var ccText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Panel.textDim)
                Spacer()
                Text(ccText)
                    .font(Panel.mono(11, weight: .bold))
                    .foregroundStyle(accent)
                    .shadow(color: accent.opacity(0.6), radius: 4)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Panel.bg0)
                    Capsule()
                        .fill(accent)
                        .frame(width: max(3, geo.size.width * value))
                        .shadow(color: accent.opacity(0.7), radius: 5)
                }
            }
            .frame(height: 6)
        }
    }
}

// MARK: - XY performance pad

/// The signature surface: X drives one CC, Y another, and finger force drives a third.
/// Reports normalised x, y (0…1, origin bottom-left) and pressure (0…1) as the finger
/// moves. A UIKit touch layer sources real `UITouch.force`; where force is unsupported
/// (most iPhones today) it reports 0 pressure and the app degrades cleanly. SwiftUI
/// draws the glowing puck, crosshair and grid over that layer.
struct XYPad: View {
    var xAccent: Color
    var yAccent: Color
    var pressureAccent: Color
    /// Called continuously while touching: (x, y, pressure), each 0…1 (origin bottom-left).
    var onChange: (Double, Double, Double) -> Void
    var onRelease: () -> Void

    // Normalised touch state (origin bottom-left) driving the visuals.
    @State private var nx: Double? = nil
    @State private var ny: Double = 0
    @State private var pressure: Double = 0

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            // Convert normalised (bottom-left) to view coordinates (top-left) for drawing.
            let p: CGPoint? = nx.map { CGPoint(x: $0 * size.width, y: (1 - ny) * size.height) }
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        RadialGradient(colors: [Panel.bg2, Panel.bg0],
                                       center: .center, startRadius: 20,
                                       endRadius: max(size.width, size.height) * 0.75)
                    )

                gridLines(size: size)

                if let p {
                    Path { path in
                        path.move(to: CGPoint(x: p.x, y: 0)); path.addLine(to: CGPoint(x: p.x, y: size.height))
                    }.stroke(xAccent.opacity(0.35), lineWidth: 1)
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: p.y)); path.addLine(to: CGPoint(x: size.width, y: p.y))
                    }.stroke(yAccent.opacity(0.35), lineWidth: 1)

                    let radius = 22 + CGFloat(pressure) * 26
                    Circle()
                        .fill(
                            RadialGradient(colors: [pressureAccent, pressureAccent.opacity(0.15)],
                                           center: .center, startRadius: 2, endRadius: radius)
                        )
                        .frame(width: radius * 2, height: radius * 2)
                        .position(p)
                        .shadow(color: pressureAccent.opacity(0.8), radius: 14)
                    Circle()
                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 2)
                        .frame(width: 20, height: 20)
                        .position(p)
                }

                if nx == nil {
                    VStack(spacing: 6) {
                        Image(systemName: "hand.draw.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(Panel.engraving)
                        Text("Joue ici — X · Y · pression")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Panel.textDim)
                    }
                }

                // The UIKit touch + force layer sits on top and owns the gesture.
                TouchForcePad { normX, normY, force, active in
                    if active {
                        nx = normX
                        ny = normY
                        pressure = force
                        onChange(normX, normY, force)
                    } else {
                        nx = nil
                        pressure = 0
                        onRelease()
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Panel.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func gridLines(size: CGSize) -> some View {
        Path { path in
            let cols = 8, rows = 8
            for c in 1..<cols {
                let x = size.width * CGFloat(c) / CGFloat(cols)
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
            }
            for r in 1..<rows {
                let y = size.height * CGFloat(r) / CGFloat(rows)
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
        }
        .stroke(Panel.hairline.opacity(0.4), lineWidth: 0.5)
    }
}

// MARK: - Knurled knob

/// A rotary knob you drag vertically to turn. Value is 0…1. Knurled edge + glowing arc.
struct KnurledKnob: View {
    @Binding var value: Double
    var accent: Color
    var label: String
    var ccText: String
    var diameter: CGFloat = 84

    @State private var dragStart: Double? = nil

    private let sweep = 270.0 // degrees of travel
    private let startAngle = 135.0

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // Track arc.
                Circle()
                    .trim(from: 0, to: sweep / 360)
                    .stroke(Panel.bg0, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(startAngle - 90))
                    .frame(width: diameter + 16, height: diameter + 16)
                // Value arc (glowing).
                Circle()
                    .trim(from: 0, to: (sweep / 360) * value)
                    .stroke(accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(startAngle - 90))
                    .frame(width: diameter + 16, height: diameter + 16)
                    .shadow(color: accent.opacity(0.7), radius: 6)

                // Knob body with knurling.
                Circle()
                    .fill(
                        LinearGradient(colors: [Panel.bg3, Panel.bg1],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .overlay(Circle().strokeBorder(Panel.hairline, lineWidth: 1))
                    .frame(width: diameter, height: diameter)
                    .overlay(knurling)

                // Pointer.
                Capsule()
                    .fill(accent)
                    .frame(width: 4, height: diameter * 0.34)
                    .offset(y: -diameter * 0.24)
                    .rotationEffect(.degrees(startAngle + sweep * value - 180 + 90))
                    .shadow(color: accent.opacity(0.8), radius: 4)
            }
            .frame(width: diameter + 16, height: diameter + 16)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if dragStart == nil { dragStart = value }
                        // Drag up to increase; full travel over ~180pt.
                        let delta = -g.translation.height / 180.0
                        value = min(1, max(0, (dragStart ?? value) + delta))
                    }
                    .onEnded { _ in dragStart = nil }
            )

            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Panel.textDim)
                .lineLimit(1)
            Text(ccText)
                .font(Panel.mono(11, weight: .bold))
                .foregroundStyle(accent)
        }
    }

    private var knurling: some View {
        ZStack {
            ForEach(0..<36, id: \.self) { i in
                Capsule()
                    .fill(Panel.engraving.opacity(0.5))
                    .frame(width: 1.5, height: 7)
                    .offset(y: -diameter / 2 + 4)
                    .rotationEffect(.degrees(Double(i) * 10))
            }
        }
        .frame(width: diameter, height: diameter)
    }
}

// MARK: - Fader

/// A vertical assignable fader. Value 0…1.
struct Fader: View {
    @Binding var value: Double
    var accent: Color
    var label: String
    var ccText: String

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let h = geo.size.height
                ZStack(alignment: .bottom) {
                    // Slot.
                    Capsule()
                        .fill(Panel.bg0)
                        .frame(width: 8)
                        .frame(maxWidth: .infinity)
                    // Fill.
                    Capsule()
                        .fill(accent)
                        .frame(width: 8, height: max(6, h * value))
                        .frame(maxWidth: .infinity)
                        .shadow(color: accent.opacity(0.6), radius: 5)
                    // Cap.
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(LinearGradient(colors: [Panel.bg3, Panel.bg2], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Panel.hairline, lineWidth: 1))
                        .overlay(Rectangle().fill(accent).frame(height: 2))
                        .frame(width: 40, height: 22)
                        .offset(y: -h * value + 11)
                        .frame(maxWidth: .infinity)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { g in
                            let v = 1 - (g.location.y / max(1, h))
                            value = min(1, max(0, v))
                        }
                )
            }
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Panel.textDim)
                .lineLimit(1)
            Text(ccText)
                .font(Panel.mono(11, weight: .bold))
                .foregroundStyle(accent)
        }
    }
}
