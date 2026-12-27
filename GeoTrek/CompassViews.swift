import SwiftUI

// MARK: - Modelli di bussola

enum CompassStyle: String, CaseIterable, Identifiable {
    case classic, marine, tactical, minimal, antique, aviation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classica"
        case .marine: return "Marina"
        case .tactical: return "Tattica"
        case .minimal: return "Essenziale"
        case .antique: return "Antica"
        case .aviation: return "Aeronautica"
        }
    }

    var subtitle: String {
        switch self {
        case .classic: return "Quadrante avorio e acciaio"
        case .marine: return "Rosa dei venti su blu notte"
        case .tactical: return "Nera, con numeri luminosi"
        case .minimal: return "Freccia e gradi, nient'altro"
        case .antique: return "Pergamena con rosa dei venti a 16 punte"
        case .aviation: return "Indicatore di prua con aeroplanino"
        }
    }
}

struct CompassView: View {
    let style: CompassStyle
    /// Direzione in gradi "srotolati" (vedi SensorManager.headingUnwrapped).
    let heading: Double

    var body: some View {
        switch style {
        case .classic: ClassicCompass(heading: heading)
        case .marine: MarineCompass(heading: heading)
        case .tactical: TacticalCompass(heading: heading)
        case .minimal: MinimalCompass(heading: heading)
        case .antique: AntiqueCompass(heading: heading)
        case .aviation: AviationCompass(heading: heading)
        }
    }
}

// MARK: - Componenti di disegno condivisi

/// Fornisce il lato del quadrato disponibile e centra il contenuto.
struct SquareReader<Content: View>: View {
    private let content: (CGFloat) -> Content

    init(@ViewBuilder content: @escaping (CGFloat) -> Content) {
        self.content = content
    }

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            content(s)
                .frame(width: s, height: s)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Tacche radiali lungo il bordo.
struct TicksShape: Shape {
    var step: Double
    var length: CGFloat   // frazione del raggio

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var a = 0.0
        while a < 359.999 {
            let rad = a * .pi / 180
            let dx = CGFloat(sin(rad))
            let dy = -CGFloat(cos(rad))
            p.move(to: CGPoint(x: c.x + dx * r, y: c.y + dy * r))
            p.addLine(to: CGPoint(x: c.x + dx * r * (1 - length), y: c.y + dy * r * (1 - length)))
            a += step
        }
        return p
    }
}

/// Stella a punte (rosa dei venti).
struct RoseShape: Shape {
    var points: Int = 4
    var innerRatio: CGFloat = 0.2

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let n = points * 2
        for i in 0..<n {
            let a = Double(i) * .pi / Double(points)
            let rr = i % 2 == 0 ? r : r * innerRatio
            let pt = CGPoint(x: c.x + rr * CGFloat(sin(a)), y: c.y - rr * CGFloat(cos(a)))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// Lancetta che parte dal centro e punta verso l'alto (poi si ruota).
struct HandShape: Shape {
    var length: CGFloat = 0.8
    var width: CGFloat = 0.06
    var tail: CGFloat = 0.12

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r * length))
        p.addLine(to: CGPoint(x: c.x + r * width, y: c.y + r * tail))
        p.addLine(to: CGPoint(x: c.x - r * width, y: c.y + r * tail))
        p.closeSubpath()
        return p
    }
}

/// Triangolo con la punta verso il basso (indice fisso in alto).
struct MarkerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct DialLabel: Identifiable {
    let text: String
    let angle: Double
    var color: Color
    var scale: CGFloat = 1

    var id: String { "\(text)-\(angle)" }

    static func cardinals(north: Color, others: Color, intercardinals: Bool = true) -> [DialLabel] {
        let names = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
        var out: [DialLabel] = []
        for (i, name) in names.enumerated() {
            let isCardinal = i % 2 == 0
            if !isCardinal && !intercardinals { continue }
            out.append(DialLabel(text: name, angle: Double(i) * 45, color: i == 0 ? north : others, scale: isCardinal ? 1 : 0.58))
        }
        return out
    }

    static func degrees(every step: Int, color: Color, scale: CGFloat = 0.5) -> [DialLabel] {
        stride(from: 0, to: 360, by: step)
            .filter { $0 % 45 != 0 }
            .map { DialLabel(text: "\($0)", angle: Double($0), color: color, scale: scale) }
    }
}

struct DialLabelsView: View {
    let labels: [DialLabel]
    var radiusFraction: CGFloat
    var fontScale: CGFloat = 0.16
    var design: Font.Design = .serif
    var weight: Font.Weight = .bold
    var upright: Bool = false

    var body: some View {
        GeometryReader { geo in
            let r = min(geo.size.width, geo.size.height) / 2
            ForEach(labels) { l in
                let a = l.angle * .pi / 180
                Text(l.text)
                    .font(.system(size: r * fontScale * l.scale, weight: weight, design: design))
                    .foregroundStyle(l.color)
                    .rotationEffect(.degrees(upright ? 0 : l.angle))
                    .position(x: geo.size.width / 2 + r * radiusFraction * CGFloat(sin(a)),
                              y: geo.size.height / 2 - r * radiusFraction * CGFloat(cos(a)))
            }
        }
    }
}

struct MetalBezel: View {
    var light: Color
    var dark: Color

    var body: some View {
        Circle().fill(AngularGradient(colors: [light, dark, light, dark, light], center: .center))
    }
}

struct GlassShine: View {
    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.0), Color.white.opacity(0.0), Color.white.opacity(0.07)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .allowsHitTesting(false)
    }
}

struct CenterCap: View {
    var size: CGFloat

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(white: 0.96), Theme.brass, Color(red: 0.35, green: 0.25, blue: 0.08)],
                                 center: .topLeading, startRadius: 0, endRadius: size))
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
    }
}

struct TopMarker: View {
    var size: CGFloat
    var color: Color = Theme.signal

    var body: some View {
        MarkerShape()
            .fill(color)
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - 1. Classica

struct ClassicCompass: View {
    let heading: Double
    private let ink = Color(red: 0.24, green: 0.15, blue: 0.08)

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let cr = r * 0.78
            ZStack {
                MetalBezel(light: Color(white: 0.96), dark: Color(white: 0.4))
                Circle().fill(Color(white: 0.07)).padding(r * 0.07)

                ZStack {
                    Circle().fill(RadialGradient(colors: [Color(red: 0.98, green: 0.94, blue: 0.84), Color(red: 0.80, green: 0.72, blue: 0.54)],
                                                 center: .center, startRadius: 0, endRadius: cr))
                    TicksShape(step: 5, length: 0.035).stroke(ink.opacity(0.7), lineWidth: 1).padding(cr * 0.04)
                    TicksShape(step: 15, length: 0.06).stroke(ink, lineWidth: 1.6).padding(cr * 0.04)
                    TicksShape(step: 30, length: 0.1).stroke(ink, lineWidth: 2.6).padding(cr * 0.04)
                    DialLabelsView(labels: DialLabel.degrees(every: 30, color: ink.opacity(0.85)), radiusFraction: 0.80, fontScale: 0.15)
                    RoseShape(points: 4, innerRatio: 0.14).fill(ink.opacity(0.9)).padding(cr * 0.55)
                    DialLabelsView(labels: DialLabel.cardinals(north: Theme.signal, others: ink), radiusFraction: 0.62, fontScale: 0.2)
                }
                .frame(width: cr * 2, height: cr * 2)
                .rotationEffect(.degrees(-heading))
                .animation(.easeOut(duration: 0.25), value: heading)

                TopMarker(size: r * 0.1).padding(.top, r * 0.02)
                CenterCap(size: r * 0.12)
                GlassShine().padding(r * 0.07)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - 2. Marina

struct MarineCompass: View {
    let heading: Double
    private let gold = Color(red: 0.88, green: 0.72, blue: 0.38)

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let cr = r * 0.80
            ZStack {
                MetalBezel(light: Color(red: 0.96, green: 0.82, blue: 0.48), dark: Color(red: 0.42, green: 0.30, blue: 0.09))
                Circle().fill(Color.black.opacity(0.65)).padding(r * 0.06)

                ZStack {
                    Circle().fill(RadialGradient(colors: [Color(red: 0.09, green: 0.22, blue: 0.36), Color(red: 0.02, green: 0.06, blue: 0.14)],
                                                 center: .center, startRadius: 0, endRadius: cr))
                    TicksShape(step: 5, length: 0.04).stroke(gold.opacity(0.55), lineWidth: 1).padding(cr * 0.02)
                    TicksShape(step: 45, length: 0.09).stroke(gold, lineWidth: 2.6).padding(cr * 0.02)
                    RoseShape(points: 4, innerRatio: 0.2)
                        .fill(LinearGradient(colors: [gold, Color(red: 0.55, green: 0.38, blue: 0.1)], startPoint: .top, endPoint: .bottom))
                        .padding(cr * 0.34)
                    RoseShape(points: 4, innerRatio: 0.22)
                        .fill(gold.opacity(0.45))
                        .padding(cr * 0.55)
                        .rotationEffect(.degrees(45))
                    DialLabelsView(labels: DialLabel.cardinals(north: Theme.signal, others: Color(red: 0.95, green: 0.9, blue: 0.78)),
                                   radiusFraction: 0.80, fontScale: 0.17)
                }
                .frame(width: cr * 2, height: cr * 2)
                .rotationEffect(.degrees(-heading))
                .animation(.easeOut(duration: 0.25), value: heading)

                TopMarker(size: r * 0.1).padding(.top, r * 0.015)
                CenterCap(size: r * 0.11)
                GlassShine().padding(r * 0.06)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - 3. Tattica

struct TacticalCompass: View {
    let heading: Double
    private let lume = Color(red: 0.62, green: 0.96, blue: 0.55)

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let cr = r * 0.88
            let n = Geo.normalized(heading)
            ZStack {
                Circle().fill(Color(white: 0.17))
                Circle().strokeBorder(Color(white: 0.34), lineWidth: r * 0.035)
                Circle().fill(Color(white: 0.02)).padding(r * 0.06)

                ZStack {
                    TicksShape(step: 2, length: 0.03).stroke(lume.opacity(0.45), lineWidth: 0.8).padding(cr * 0.02)
                    TicksShape(step: 10, length: 0.06).stroke(lume.opacity(0.85), lineWidth: 1.5).padding(cr * 0.02)
                    TicksShape(step: 30, length: 0.1).stroke(lume, lineWidth: 2.6).padding(cr * 0.02)
                    DialLabelsView(labels: DialLabel.degrees(every: 30, color: lume.opacity(0.9)), radiusFraction: 0.80, fontScale: 0.15,
                                   design: .default, weight: .semibold)
                    DialLabelsView(labels: DialLabel.cardinals(north: Theme.signal, others: lume), radiusFraction: 0.60, fontScale: 0.21,
                                   design: .default, weight: .semibold)
                }
                .frame(width: cr * 2, height: cr * 2)
                .rotationEffect(.degrees(-heading))
                .animation(.easeOut(duration: 0.25), value: heading)

                Rectangle().fill(lume.opacity(0.16)).frame(width: 1, height: cr * 1.5)
                Rectangle().fill(lume.opacity(0.16)).frame(width: cr * 1.5, height: 1)

                ZStack {
                    Circle().fill(Color(white: 0.04))
                    Circle().strokeBorder(lume.opacity(0.5), lineWidth: 1.5)
                    VStack(spacing: 0) {
                        Text("\(Int(n.rounded()) % 360)°")
                            .font(.system(size: r * 0.2, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(lume)
                        Text(Geo.cardinal(n))
                            .font(.system(size: r * 0.1, weight: .medium))
                            .foregroundStyle(lume.opacity(0.7))
                    }
                }
                .frame(width: r * 0.56, height: r * 0.56)

                TopMarker(size: r * 0.1, color: .white).padding(.top, r * 0.01)
                GlassShine().padding(r * 0.06)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - 4. Essenziale

struct MinimalCompass: View {
    let heading: Double

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let n = Geo.normalized(heading)
            ZStack {
                Circle().fill(Color(white: 0.11))
                Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1.5)

                ZStack {
                    TicksShape(step: 15, length: 0.04).stroke(Color.white.opacity(0.3), lineWidth: 1.5).padding(r * 0.06)
                    TicksShape(step: 90, length: 0.08).stroke(Color.white.opacity(0.9), lineWidth: 3).padding(r * 0.06)
                    DialLabelsView(labels: DialLabel.cardinals(north: Theme.signal, others: .white, intercardinals: false),
                                   radiusFraction: 0.76, fontScale: 0.14, design: .rounded, weight: .semibold, upright: true)
                    HandShape(length: 0.64, width: 0.075, tail: 0).fill(Theme.signal)
                    HandShape(length: 0.64, width: 0.045, tail: 0).fill(Color.white.opacity(0.5)).rotationEffect(.degrees(180))
                }
                .rotationEffect(.degrees(-heading))
                .animation(.easeOut(duration: 0.25), value: heading)

                Circle().fill(Color(white: 0.11)).frame(width: r * 0.62, height: r * 0.62)
                VStack(spacing: 0) {
                    Text("\(Int(n.rounded()) % 360)°")
                        .font(.system(size: r * 0.24, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(Geo.cardinal(n))
                        .font(.system(size: r * 0.11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                }
                TopMarker(size: r * 0.09).padding(.top, r * 0.005)
            }
        }
    }
}

// MARK: - 5. Antica

/// Pergamena con rosa dei venti a 16 punte, come sulle carte nautiche d'epoca.
struct AntiqueCompass: View {
    let heading: Double
    private let ink = Color(red: 0.30, green: 0.17, blue: 0.08)
    private let red = Color(red: 0.62, green: 0.12, blue: 0.10)

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let cr = r * 0.82
            ZStack {
                MetalBezel(light: Color(red: 0.80, green: 0.55, blue: 0.30), dark: Color(red: 0.32, green: 0.18, blue: 0.08))
                Circle().fill(Color(red: 0.22, green: 0.12, blue: 0.05)).padding(r * 0.06)

                ZStack {
                    Circle().fill(RadialGradient(colors: [Color(red: 0.96, green: 0.90, blue: 0.74), Color(red: 0.78, green: 0.64, blue: 0.40)],
                                                 center: .center, startRadius: 0, endRadius: cr))
                    Circle().strokeBorder(ink.opacity(0.8), lineWidth: 1.5).padding(cr * 0.02)
                    Circle().strokeBorder(ink.opacity(0.5), lineWidth: 1).padding(cr * 0.14)
                    TicksShape(step: 5, length: 0.04).stroke(ink.opacity(0.6), lineWidth: 0.8).padding(cr * 0.02)
                    TicksShape(step: 30, length: 0.1).stroke(ink, lineWidth: 2).padding(cr * 0.02)
                    // punte secondarie (16 venti), poi le principali
                    RoseShape(points: 8, innerRatio: 0.3).fill(ink.opacity(0.35)).padding(cr * 0.28)
                    RoseShape(points: 4, innerRatio: 0.16).fill(ink.opacity(0.85)).padding(cr * 0.2)
                    RoseShape(points: 4, innerRatio: 0.2).fill(red.opacity(0.9)).padding(cr * 0.44).rotationEffect(.degrees(45))
                    DialLabelsView(labels: DialLabel.cardinals(north: red, others: ink), radiusFraction: 0.84, fontScale: 0.16)
                    // fiordaliso a nord
                    Text("\u{269C}").font(.system(size: cr * 0.2)).foregroundStyle(red)
                        .offset(y: -cr * 0.58)
                }
                .frame(width: cr * 2, height: cr * 2)
                .rotationEffect(.degrees(-heading))
                .animation(.easeOut(duration: 0.25), value: heading)

                TopMarker(size: r * 0.1, color: red).padding(.top, r * 0.015)
                CenterCap(size: r * 0.1)
                GlassShine().padding(r * 0.06)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - 6. Aeronautica

/// Indicatore di prua da cruscotto: quadrante nero con numeri ogni 30°, aeroplanino fisso al centro.
struct AviationCompass: View {
    let heading: Double
    private let white = Color(white: 0.95)
    private let amber = Color(red: 1.0, green: 0.62, blue: 0.1)

    private static func dialLabels(white: Color, amber: Color) -> [DialLabel] {
        var out: [DialLabel] = []
        for i in stride(from: 0, to: 36, by: 3) {
            let deg: Int = i * 10
            var text: String = String(i)
            if deg == 0 { text = "N" }
            if deg == 90 { text = "E" }
            if deg == 180 { text = "S" }
            if deg == 270 { text = "O" }
            let color: Color = deg == 0 ? amber : white
            let scale: CGFloat = text.count == 1 ? 1.15 : 1.0
            out.append(DialLabel(text: text, angle: Double(deg), color: color, scale: scale))
        }
        return out
    }

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let cr = r * 0.9
            let n = Geo.normalized(heading)
            ZStack {
                Circle().fill(Color(white: 0.16))
                Circle().strokeBorder(Color(white: 0.4), lineWidth: r * 0.04)
                Circle().fill(Color(white: 0.03)).padding(r * 0.07)

                ZStack {
                    TicksShape(step: 5, length: 0.04).stroke(white.opacity(0.8), lineWidth: 1.2).padding(cr * 0.02)
                    TicksShape(step: 10, length: 0.075).stroke(white, lineWidth: 1.8).padding(cr * 0.02)
                    DialLabelsView(labels: Self.dialLabels(white: white, amber: amber), radiusFraction: 0.72, fontScale: 0.15,
                                   design: .default, weight: .semibold)
                }
                .frame(width: cr * 2, height: cr * 2)
                .rotationEffect(.degrees(-heading))
                .animation(.easeOut(duration: 0.25), value: heading)

                // aeroplanino fisso
                ZStack {
                    Capsule().fill(white).frame(width: r * 0.07, height: r * 0.62)
                    Capsule().fill(white).frame(width: r * 0.5, height: r * 0.07).offset(y: -r * 0.06)
                    Capsule().fill(white).frame(width: r * 0.2, height: r * 0.05).offset(y: r * 0.25)
                }
                // indice di prua (lubber line)
                Rectangle().fill(amber).frame(width: 3, height: r * 0.16).frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, r * 0.07)
                Text("\(Int(n.rounded()) % 360)°")
                    .font(.system(size: r * 0.11, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(amber)
                    .offset(y: r * 0.52)
                GlassShine().padding(r * 0.07)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}
