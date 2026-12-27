import SwiftUI

enum AltimeterStyle: String, CaseIterable, Identifiable {
    case classic, aviation, digital, arc, vintage, vertical

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classico"
        case .aviation: return "Aeronautico"
        case .digital: return "Digitale"
        case .arc: return "Ad arco"
        case .vintage: return "Vintage"
        case .vertical: return "Verticale"
        }
    }

    var subtitle: String {
        switch self {
        case .classic: return "Due lancette: 1000 m e 100 m per giro"
        case .aviation: return "Tre lancette e finestrella dei metri"
        case .digital: return "Cifre luminose con nastro verticale"
        case .arc: return "Arco da 0 a 5000 m"
        case .vintage: return "Ottone e quadrante color crema"
        case .vertical: return "Colonna da 0 a 5000 m con lettura grande"
        }
    }
}

/// Sceglie il modello di altimetro.
struct AltimeterView: View {
    let style: AltimeterStyle
    let altitude: Double

    var body: some View {
        switch style {
        case .classic: AltimeterDial(altitude: altitude)
        case .aviation: AviationAltimeter(altitude: altitude)
        case .digital: DigitalAltimeter(altitude: altitude)
        case .arc: ArcAltimeter(altitude: altitude)
        case .vintage: VintageAltimeter(altitude: altitude)
        case .vertical: VerticalAltimeter(altitude: altitude)
        }
    }
}

/// Altimetro analogico: lancetta corta = 1000 m per giro, lancetta lunga = 100 m per giro.
struct AltimeterDial: View {
    let altitude: Double

    var body: some View {
        SquareReader { s in
            let r = s / 2
            ZStack {
                MetalBezel(light: Color(white: 0.95), dark: Color(white: 0.38))
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.17), Color(white: 0.03)], center: .center, startRadius: 0, endRadius: r))
                    .padding(r * 0.07)

                TicksShape(step: 3.6, length: 0.035).stroke(Color.white.opacity(0.4), lineWidth: 0.8).padding(r * 0.1)
                TicksShape(step: 36, length: 0.09).stroke(Color.white, lineWidth: 2.4).padding(r * 0.1)

                DialLabelsView(labels: (0..<10).map { DialLabel(text: "\($0)", angle: Double($0) * 36, color: .white) },
                               radiusFraction: 0.68, fontScale: 0.2, design: .default, weight: .medium, upright: true)

                Text("m")
                    .font(.system(size: r * 0.13, weight: .medium))
                    .foregroundStyle(Theme.brass)
                    .offset(y: r * 0.36)

                HandShape(length: 0.5, width: 0.07, tail: 0.1)
                    .fill(Color.white)
                    .rotationEffect(.degrees(altitude / 1000 * 360))
                HandShape(length: 0.8, width: 0.03, tail: 0.18)
                    .fill(Theme.brass)
                    .rotationEffect(.degrees(altitude / 100 * 360))
                CenterCap(size: r * 0.12)
                GlassShine().padding(r * 0.07)
            }
            .animation(.easeOut(duration: 0.4), value: altitude)
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - Aeronautico

/// Tre lancette (10 000 m, 1000 m, 100 m) con finestrella digitale.
struct AviationAltimeter: View {
    let altitude: Double

    var body: some View {
        SquareReader { s in
            AviationFace(altitude: altitude, r: s / 2)
        }
    }
}

private struct AviationFace: View {
    let altitude: Double
    let r: CGFloat
    private let amber = Color(red: 1.0, green: 0.62, blue: 0.1)

    private var dial: some View {
        ZStack {
            Circle().fill(Color(white: 0.16))
            Circle().strokeBorder(Color(white: 0.42), lineWidth: r * 0.05)
            Circle().fill(Color(white: 0.03)).padding(r * 0.07)
            TicksShape(step: 3.6, length: 0.03).stroke(Color.white.opacity(0.5), lineWidth: 0.8).padding(r * 0.1)
            TicksShape(step: 36, length: 0.085).stroke(Color.white, lineWidth: 2.2).padding(r * 0.1)
            DialLabelsView(labels: Self.numbers(), radiusFraction: 0.70, fontScale: 0.2,
                           design: .default, weight: .semibold, upright: true)
        }
    }

    private static func numbers() -> [DialLabel] {
        var out: [DialLabel] = []
        for i in 0..<10 {
            out.append(DialLabel(text: String(i), angle: Double(i) * 36, color: Color.white))
        }
        return out
    }

    private var window: some View {
        ZStack {
            Text(String(Int(altitude.rounded())))
                .font(.system(size: r * 0.13, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.white)
                .padding(.horizontal, r * 0.06)
                .padding(.vertical, r * 0.02)
                .background(Color.black, in: RoundedRectangle(cornerRadius: 3))
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.white.opacity(0.5), lineWidth: 1))
                .offset(y: -r * 0.28)
            Text("ALT m")
                .font(.system(size: r * 0.09, weight: .medium))
                .foregroundStyle(Theme.brass)
                .offset(y: r * 0.3)
        }
    }

    private var hands: some View {
        ZStack {
            MarkerShape().fill(Color.white).frame(width: r * 0.12, height: r * 0.12)
                .offset(y: -r * 0.8)
                .rotationEffect(.degrees(altitude / 10000 * 360))
            HandShape(length: 0.5, width: 0.07, tail: 0.1).fill(Color.white)
                .rotationEffect(.degrees(altitude / 1000 * 360))
            HandShape(length: 0.82, width: 0.035, tail: 0.18).fill(amber)
                .rotationEffect(.degrees(altitude / 100 * 360))
            CenterCap(size: r * 0.12)
        }
    }

    var body: some View {
        ZStack {
            dial
            window
            hands
            GlassShine().padding(r * 0.07)
        }
        .animation(.easeOut(duration: 0.4), value: altitude)
        .shadow(color: Color.black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
    }
}

// MARK: - Digitale

/// Display a cifre luminose con nastro verticale che scorre.
struct DigitalAltimeter: View {
    let altitude: Double

    var body: some View {
        SquareReader { s in
            DigitalFace(altitude: altitude, r: s / 2)
        }
    }
}

private struct DigitalFace: View {
    let altitude: Double
    let r: CGFloat
    private let lume = Color(red: 0.55, green: 0.95, blue: 0.5)

    private func tape(width w: CGFloat, height h: CGFloat) -> some View {
        let ppm: CGFloat = h / 100
        let first: Double = (altitude / 10).rounded(.down)
        return ZStack {
            ForEach(-6..<7, id: \.self) { i in
                tick(value: (first + Double(i)) * 10, width: w, height: h, ppm: ppm)
            }
        }
    }

    private func tick(value v: Double, width w: CGFloat, height h: CGFloat, ppm: CGFloat) -> some View {
        let y: CGFloat = h / 2 - CGFloat(v - altitude) * ppm
        return ZStack {
            Rectangle().fill(lume.opacity(0.8)).frame(width: w * 0.16, height: 1.5)
                .position(x: w * 0.9, y: y)
            Text("\(Int(v))")
                .font(.system(size: r * 0.11, weight: .medium, design: .monospaced))
                .foregroundStyle(lume.opacity(0.6))
                .position(x: w * 0.9 - r * 0.2, y: y)
        }
    }

    private var readout: some View {
        VStack(spacing: 0) {
            Text("\(Int(altitude.rounded()))")
                .font(.system(size: r * 0.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(lume)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("metri")
                .font(.system(size: r * 0.12, weight: .medium))
                .foregroundStyle(lume.opacity(0.7))
        }
        .padding(.horizontal, r * 0.2)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: r * 0.28, style: .continuous).fill(Color(white: 0.16))
            RoundedRectangle(cornerRadius: r * 0.24, style: .continuous).fill(Color(white: 0.02)).padding(r * 0.06)
            GeometryReader { geo in
                tape(width: geo.size.width, height: geo.size.height)
            }
            .padding(r * 0.12)
            .clipShape(RoundedRectangle(cornerRadius: r * 0.12))
            readout
            Rectangle().fill(Theme.signal.opacity(0.9)).frame(height: 2).padding(.horizontal, r * 0.12)
        }
        .animation(.easeOut(duration: 0.4), value: altitude)
        .shadow(color: Color.black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
    }
}

// MARK: - Ad arco

/// Arco di 270° da 0 a 5000 m, con valore al centro.
struct ArcAltimeter: View {
    let altitude: Double
    private let maxAlt: Double = 5000

    private var fraction: Double { max(0, min(1, altitude / maxAlt)) }

    var body: some View {
        SquareReader { s in
            ArcFace(altitude: altitude, fraction: fraction, r: s / 2)
        }
    }
}

private struct ArcFace: View {
    let altitude: Double
    let fraction: Double
    let r: CGFloat

    private var track: some View {
        Circle().trim(from: 0, to: 0.75)
            .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: r * 0.14, lineCap: .round))
            .rotationEffect(.degrees(135))
            .padding(r * 0.16)
    }

    private var fill: some View {
        let colors: [Color] = [Color(red: 0.3, green: 0.8, blue: 0.5), Theme.brass, Theme.signal]
        let gradient = AngularGradient(colors: colors, center: .center, startAngle: .degrees(0), endAngle: .degrees(270))
        return Circle().trim(from: 0, to: 0.75 * fraction)
            .stroke(gradient, style: StrokeStyle(lineWidth: r * 0.14, lineCap: .round))
            .rotationEffect(.degrees(135))
            .padding(r * 0.16)
    }

    private func labelPoint(_ i: Int) -> CGPoint {
        let deg: Double = 135.0 + 270.0 * Double(i) / 5.0
        let rad: Double = deg * Double.pi / 180.0
        let radius: Double = Double(r) * 0.56
        let x: Double = Double(r) + radius * cos(rad)
        let y: Double = Double(r) + radius * sin(rad)
        return CGPoint(x: x, y: y)
    }

    private var labels: some View {
        ForEach(0..<6, id: \.self) { i in
            Text("\(i)")
                .font(.system(size: r * 0.11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.7))
                .position(labelPoint(i))
        }
    }

    private var readout: some View {
        VStack(spacing: 0) {
            Text("\(Int(altitude.rounded()))")
                .font(.system(size: r * 0.4, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("metri (0-5 km)")
                .font(.system(size: r * 0.09))
                .foregroundStyle(Theme.brass)
        }
        .frame(width: r * 1.1)
    }

    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.08))
            track
            fill
            labels
            readout
        }
        .animation(.easeOut(duration: 0.4), value: altitude)
        .shadow(color: Color.black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
    }
}

// MARK: - Scelta del modello di altimetro

struct AltimeterPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var styleRaw: String
    let altitude: Double

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(AltimeterStyle.allCases) { st in
                        Button {
                            styleRaw = st.rawValue
                            UISelectionFeedbackGenerator().selectionChanged()
                            dismiss()
                        } label: {
                            VStack(spacing: 8) {
                                AltimeterView(style: st, altitude: altitude)
                                    .frame(height: 150)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20)
                                            .stroke(Theme.brass, lineWidth: styleRaw == st.rawValue ? 3 : 0)
                                            .padding(-4)
                                    )
                                Text(st.title).font(.headline)
                                Text(st.subtitle).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Modello di altimetro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
