import SwiftUI

/// Angoli di inclinazione ricavati dalla gravità (telefono appoggiato in piano).
struct FlatTilt {
    /// Gradi: positivo se il lato destro è più basso.
    var x: Double
    /// Gradi: positivo se il lato superiore è più alto.
    var y: Double

    init(_ s: MotionSample) {
        x = atan2(s.gx, -s.gz) * 180 / .pi
        y = atan2(-s.gy, -s.gz) * 180 / .pi
    }
}

enum LevelModel: Int, CaseIterable, Identifiable {
    case circular, tubes, digital

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .circular: return "A bolla"
        case .tubes: return "A tubi"
        case .digital: return "Digitale"
        }
    }
}

struct LevelView: View {
    @EnvironmentObject private var motion: MotionManager
    @AppStorage("levelModel") private var modelRaw = 0
    @AppStorage("levelOffsetX") private var offsetX = 0.0
    @AppStorage("levelOffsetY") private var offsetY = 0.0

    private var model: LevelModel { LevelModel(rawValue: modelRaw) ?? .circular }
    private var raw: FlatTilt { FlatTilt(motion.sample) }
    private var tx: Double { raw.x - offsetX }
    private var ty: Double { raw.y - offsetY }
    private var isFlat: Bool { abs(motion.sample.gz) > 0.6 }
    private var isLevel: Bool { isFlat && hypot(tx, ty) < 0.4 }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Modello", selection: $modelRaw) {
                    ForEach(LevelModel.allCases) { m in Text(m.title).tag(m.rawValue) }
                }
                .pickerStyle(.segmented)

                Group {
                    switch model {
                    case .circular: BubbleLevel(tx: tx, ty: ty, level: isLevel)
                    case .tubes: TubeLevel(tx: tx, ty: ty, level: isLevel)
                    case .digital: DigitalLevel(tx: tx, ty: ty, level: isLevel)
                    }
                }
                .frame(maxWidth: 340)
                .opacity(isFlat ? 1 : 0.35)
                .card()

                VStack(alignment: .leading, spacing: 10) {
                    Text(isFlat ? "Appoggia il telefono sulla superficie da controllare." : "Metti il telefono in piano, con lo schermo verso l'alto.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Button("Azzera qui") {
                            offsetX = raw.x
                            offsetY = raw.y
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Ripristina") {
                            offsetX = 0
                            offsetY = 0
                        }
                        .buttonStyle(.bordered)
                    }
                    .tint(Theme.brass)
                    Text("\"Azzera qui\" serve a tarare lo strumento: appoggialo su una superficie che sai essere in piano.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .card()
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Livella")
        .keepScreenAwake()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
        .sensoryFeedback(.success, trigger: isLevel) { _, new in new }
    }
}

// MARK: - Bolla circolare

struct BubbleLevel: View {
    let tx: Double
    let ty: Double
    let level: Bool

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let maxOffset = r * 0.62
            // 10° di inclinazione = bolla al bordo
            var dx = -tx / 10 * maxOffset
            var dy = -ty / 10 * maxOffset
            let len = hypot(dx, dy)
            if len > maxOffset {
                dx = dx / len * maxOffset
                dy = dy / len * maxOffset
            }
            return ZStack {
                MetalBezel(light: Color(white: 0.92), dark: Color(white: 0.35))
                Circle()
                    .fill(RadialGradient(colors: [Color(red: 0.80, green: 0.95, blue: 0.55), Color(red: 0.45, green: 0.70, blue: 0.25)],
                                         center: .center, startRadius: 0, endRadius: r))
                    .padding(r * 0.08)
                Circle().stroke(Color.black.opacity(0.45), lineWidth: 1.5).frame(width: r * 0.36, height: r * 0.36)
                Circle().stroke(Color.black.opacity(0.3), lineWidth: 1).frame(width: r * 0.9, height: r * 0.9)
                Rectangle().fill(Color.black.opacity(0.25)).frame(width: 1, height: r * 1.7)
                Rectangle().fill(Color.black.opacity(0.25)).frame(width: r * 1.7, height: 1)
                Circle()
                    .fill(RadialGradient(colors: [Color.white.opacity(0.95), Color.white.opacity(0.35)],
                                         center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: r * 0.25))
                    .overlay(Circle().stroke(level ? Color.green : Color.black.opacity(0.4), lineWidth: level ? 4 : 1.5))
                    .frame(width: r * 0.34, height: r * 0.34)
                    .offset(x: dx, y: dy)
                    .animation(.easeOut(duration: 0.1), value: dx)
                GlassShine().padding(r * 0.08)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - Livella a tubi

struct TubeLevel: View {
    let tx: Double
    let ty: Double
    let level: Bool

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                // tubo orizzontale
                tube(value: -tx, vertical: false)
                    .frame(height: 70)
                // tubo verticale
                tube(value: -ty, vertical: true)
                    .frame(width: 70, height: 220)
            }
            .frame(maxWidth: .infinity)
            Text("Orizzontale \(String(format: "%+.1f", tx))°   Verticale \(String(format: "%+.1f", ty))°")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func tube(value: Double, vertical: Bool) -> some View {
        GeometryReader { geo in
            let length = vertical ? geo.size.height : geo.size.width
            let thickness = vertical ? geo.size.width : geo.size.height
            let travel = length / 2 - thickness * 0.55
            let pos = max(-1, min(1, value / 10)) * travel
            let ok = abs(value) < 0.4
            ZStack {
                Capsule()
                    .fill(LinearGradient(colors: [Color(red: 0.88, green: 0.97, blue: 0.62), Color(red: 0.55, green: 0.78, blue: 0.28)],
                                         startPoint: vertical ? .leading : .top, endPoint: vertical ? .trailing : .bottom))
                Capsule().strokeBorder(Color(white: 0.75), lineWidth: 4)
                // riferimenti centrali
                Rectangle().fill(Color.black.opacity(0.5))
                    .frame(width: vertical ? thickness * 0.7 : 1.5, height: vertical ? 1.5 : thickness * 0.7)
                    .offset(x: vertical ? 0 : -thickness * 0.45, y: vertical ? -thickness * 0.45 : 0)
                Rectangle().fill(Color.black.opacity(0.5))
                    .frame(width: vertical ? thickness * 0.7 : 1.5, height: vertical ? 1.5 : thickness * 0.7)
                    .offset(x: vertical ? 0 : thickness * 0.45, y: vertical ? thickness * 0.45 : 0)
                Ellipse()
                    .fill(RadialGradient(colors: [Color.white.opacity(0.95), Color.white.opacity(0.4)],
                                         center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: thickness * 0.4))
                    .overlay(Ellipse().stroke(ok ? Color.green : Color.black.opacity(0.35), lineWidth: ok ? 3 : 1))
                    .frame(width: thickness * 0.62, height: thickness * 0.62)
                    .offset(x: vertical ? 0 : pos, y: vertical ? pos : 0)
                    .animation(.easeOut(duration: 0.1), value: pos)
            }
        }
    }
}

// MARK: - Livella digitale

struct DigitalLevel: View {
    let tx: Double
    let ty: Double
    let level: Bool

    var body: some View {
        VStack(spacing: 14) {
            LCDReadout(text: level ? "0.0" : String(format: "%.1f", hypot(tx, ty)), unit: level ? "in piano" : "gradi di inclinazione", size: 64,
                       color: level ? Color.green : Color(red: 1.0, green: 0.72, blue: 0.2))
            HStack {
                axis("Destra / sinistra", tx)
                Spacer()
                axis("Su / giù", ty)
            }
        }
    }

    private func axis(_ title: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text("\(String(format: "%+.1f", v))°  (\(String(format: "%+.1f", tan(v * .pi / 180) * 100))%)")
                .font(.subheadline.monospacedDigit())
        }
    }
}
