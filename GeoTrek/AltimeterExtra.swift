import SwiftUI

// MARK: - Vintage (ottone e quadrante crema)

/// Altimetro d'epoca: stesse due lancette del classico (1000 m e 100 m per giro), ma in ottone e carta color crema.
struct VintageAltimeter: View {
    let altitude: Double

    var body: some View {
        SquareReader { s in
            VintageFace(altitude: altitude, r: s / 2)
        }
    }
}

private struct VintageFace: View {
    let altitude: Double
    let r: CGFloat
    private let ink = Color(red: 0.24, green: 0.15, blue: 0.08)
    private let red = Color(red: 0.62, green: 0.14, blue: 0.10)

    private func numbers() -> [DialLabel] {
        var out: [DialLabel] = []
        for i in 0..<10 {
            out.append(DialLabel(text: String(i), angle: Double(i) * 36, color: ink))
        }
        return out
    }

    private var dial: some View {
        ZStack {
            MetalBezel(light: Color(red: 0.96, green: 0.82, blue: 0.48), dark: Color(red: 0.42, green: 0.30, blue: 0.09))
            Circle()
                .fill(RadialGradient(colors: [Color(red: 0.98, green: 0.94, blue: 0.84), Color(red: 0.80, green: 0.72, blue: 0.54)],
                                     center: .center, startRadius: 0, endRadius: r))
                .padding(r * 0.07)
            TicksShape(step: 3.6, length: 0.035).stroke(ink.opacity(0.6), lineWidth: 0.8).padding(r * 0.1)
            TicksShape(step: 36, length: 0.09).stroke(ink, lineWidth: 2.4).padding(r * 0.1)
            DialLabelsView(labels: numbers(), radiusFraction: 0.68, fontScale: 0.2,
                           design: .serif, weight: .medium, upright: true)
        }
    }

    private var captions: some View {
        ZStack {
            Text("ALTIMETRO")
                .font(.system(size: r * 0.1, weight: .medium, design: .serif))
                .foregroundStyle(ink.opacity(0.85))
                .offset(y: -r * 0.3)
            Text("metri")
                .font(.system(size: r * 0.12, weight: .regular, design: .serif))
                .italic()
                .foregroundStyle(ink.opacity(0.85))
                .offset(y: r * 0.36)
        }
    }

    private var hands: some View {
        ZStack {
            HandShape(length: 0.5, width: 0.07, tail: 0.1)
                .fill(ink)
                .rotationEffect(.degrees(altitude / 1000 * 360))
            HandShape(length: 0.8, width: 0.03, tail: 0.18)
                .fill(red)
                .rotationEffect(.degrees(altitude / 100 * 360))
            CenterCap(size: r * 0.12)
        }
    }

    var body: some View {
        ZStack {
            dial
            captions
            hands
            GlassShine().padding(r * 0.07)
        }
        .animation(.easeOut(duration: 0.4), value: altitude)
        .shadow(color: Color.black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
    }
}

// MARK: - Verticale

/// Colonna verticale da 0 a 5000 m con lettura grande accanto.
struct VerticalAltimeter: View {
    let altitude: Double

    var body: some View {
        SquareReader { s in
            VerticalFace(altitude: altitude, r: s / 2)
        }
    }
}

private struct VerticalFace: View {
    let altitude: Double
    let r: CGFloat
    private let maxAlt: Double = 5000

    private var fraction: CGFloat {
        CGFloat(max(0, min(1, altitude / maxAlt)))
    }

    private func bar(height h: CGFloat) -> some View {
        let barWidth: CGFloat = r * 0.2
        let filled: CGFloat = max(barWidth, h * fraction)
        let colors: [Color] = [Color(red: 0.3, green: 0.8, blue: 0.5), Theme.brass, Theme.signal]
        return ZStack(alignment: .bottom) {
            Capsule().fill(Color.white.opacity(0.12)).frame(width: barWidth, height: h)
            Capsule()
                .fill(LinearGradient(colors: colors, startPoint: .bottom, endPoint: .top))
                .frame(width: barWidth, height: filled)
        }
    }

    private func tick(_ i: Int, height h: CGFloat) -> some View {
        let major: Bool = i % 2 == 0
        let y: CGFloat = h * (1 - CGFloat(i) / 10)
        return HStack(spacing: 4) {
            Rectangle()
                .fill(Color.white.opacity(major ? 0.85 : 0.4))
                .frame(width: major ? r * 0.16 : r * 0.09, height: 1.5)
            if major {
                Text("\(i / 2)")
                    .font(.system(size: r * 0.1, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.7))
            }
        }
        .frame(width: r * 0.4, alignment: .leading)
        .position(x: r * 0.2, y: y)
    }

    private func scale(height h: CGFloat) -> some View {
        HStack(spacing: r * 0.04) {
            bar(height: h)
            ZStack {
                ForEach(0..<11, id: \.self) { i in
                    tick(i, height: h)
                }
            }
            .frame(width: r * 0.4, height: h)
        }
    }

    private var readout: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(Int(altitude.rounded()))")
                .font(.system(size: r * 0.42, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("metri s.l.m.")
                .font(.system(size: r * 0.1))
                .foregroundStyle(Theme.brass)
            Text("scala 0–5 km")
                .font(.system(size: r * 0.08))
                .foregroundStyle(Color.white.opacity(0.5))
                .padding(.top, r * 0.06)
        }
    }

    var body: some View {
        let h: CGFloat = r * 1.6
        return ZStack {
            RoundedRectangle(cornerRadius: r * 0.22, style: .continuous).fill(Color(white: 0.12))
            RoundedRectangle(cornerRadius: r * 0.22, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1.5)
            HStack(spacing: r * 0.12) {
                scale(height: h)
                readout
            }
            .padding(.horizontal, r * 0.16)
        }
        .animation(.easeOut(duration: 0.4), value: altitude)
        .shadow(color: Color.black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
    }
}
