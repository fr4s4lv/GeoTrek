import SwiftUI
import Charts

// MARK: - Inclinometro (orizzonte artificiale)

struct InclinometerView: View {
    @EnvironmentObject private var motion: MotionManager
    @State private var mode = 0                // 0 = telefono in piano, 1 = telefono in verticale
    @State private var offsetPitch = 0.0
    @State private var offsetRoll = 0.0

    /// (beccheggio, rollio) in gradi.
    /// Beccheggio positivo = lato alto sollevato / telefono inclinato all'indietro. Rollio positivo = lato destro più basso.
    private var angles: (pitch: Double, roll: Double) {
        let s = motion.sample
        if mode == 0 {
            return (atan2(-s.gy, -s.gz) * 180 / .pi, atan2(s.gx, -s.gz) * 180 / .pi)
        }
        return (atan2(-s.gz, -s.gy) * 180 / .pi, atan2(s.gx, -s.gy) * 180 / .pi)
    }

    private var pitch: Double { angles.pitch - offsetPitch }
    private var roll: Double { angles.roll - offsetRoll }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Posizione", selection: $mode) {
                    Text("In piano").tag(0)
                    Text("In verticale").tag(1)
                }
                .pickerStyle(.segmented)

                Horizon(pitch: pitch, roll: roll)
                    .frame(maxWidth: 320)
                    .card()

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        reading("Pendenza avanti/indietro", pitch)
                        Spacer()
                        reading("Laterale", roll)
                    }
                    HStack(spacing: 12) {
                        Button("Azzera qui") {
                            offsetPitch = angles.pitch
                            offsetRoll = angles.roll
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Ripristina") {
                            offsetPitch = 0
                            offsetRoll = 0
                        }
                        .buttonStyle(.bordered)
                    }
                    .tint(Theme.brass)
                    Text(mode == 0
                         ? "Appoggia il telefono sulla superficie (per esempio una rampa o un tetto) con la parte alta rivolta nel senso della pendenza."
                         : "Tieni il telefono dritto, con lo schermo verso di te, appoggiato a una parete, a un albero o a un palo.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .card()
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Inclinometro")
        .keepScreenAwake()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
    }

    private func reading(_ title: String, _ deg: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text("\(String(format: "%+.1f", deg))°")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text("Pendenza \(String(format: "%.0f", abs(tan(deg * .pi / 180)) * 100))%")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.brass)
        }
    }
}

/// Orizzonte artificiale: cielo e terra che si muovono con il telefono.
struct Horizon: View {
    let pitch: Double
    let roll: Double

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let pixelsPerDegree = r / 45
            return ZStack {
                ZStack {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [Color(red: 0.18, green: 0.42, blue: 0.75), Color(red: 0.55, green: 0.78, blue: 0.95)], startPoint: .top, endPoint: .bottom)
                        LinearGradient(colors: [Color(red: 0.50, green: 0.36, blue: 0.20), Color(red: 0.28, green: 0.19, blue: 0.09)], startPoint: .top, endPoint: .bottom)
                    }
                    .frame(width: s * 3, height: s * 6)
                    Rectangle().fill(Color.white).frame(width: s * 3, height: 2)
                    // scala dei gradi
                    ForEach([-30, -20, -10, 10, 20, 30], id: \.self) { d in
                        VStack(spacing: 2) {
                            Rectangle().fill(Color.white.opacity(0.9)).frame(width: abs(d) % 20 == 0 ? r * 0.5 : r * 0.3, height: 1.5)
                        }
                        .offset(y: -CGFloat(d) * pixelsPerDegree)
                    }
                }
                .offset(y: CGFloat(pitch) * pixelsPerDegree)
                .rotationEffect(.degrees(-roll))
                .frame(width: s, height: s)
                .clipShape(Circle())
                .animation(.easeOut(duration: 0.1), value: pitch)
                .animation(.easeOut(duration: 0.1), value: roll)

                Circle().strokeBorder(LinearGradient(colors: [Color(white: 0.95), Color(white: 0.35), Color(white: 0.85)],
                                                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: r * 0.09)
                // simbolo fisso del telefono
                Path { p in
                    p.move(to: CGPoint(x: r * 0.3, y: r))
                    p.addLine(to: CGPoint(x: r * 0.8, y: r))
                    p.move(to: CGPoint(x: r * 1.2, y: r))
                    p.addLine(to: CGPoint(x: r * 1.7, y: r))
                }
                .stroke(Theme.brass, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                Circle().fill(Theme.brass).frame(width: 10, height: 10)
                GlassShine()
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}

// MARK: - Accelerometro e giroscopio

struct AccelerometerView: View {
    @EnvironmentObject private var motion: MotionManager

    private struct Point: Identifiable {
        let id: Int
        let g: Double
    }

    @State private var history: [Point] = []
    @State private var counter = 0
    @State private var maxG = 0.0

    private var s: MotionSample { motion.sample }
    private var totalG: Double { sqrt(pow(s.gx + s.ax, 2) + pow(s.gy + s.ay, 2) + pow(s.gz + s.az, 2)) }
    private var userG: Double { sqrt(s.ax * s.ax + s.ay * s.ay + s.az * s.az) }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("Forza G").font(.footnote).foregroundStyle(.secondary)
                    Text("\(String(format: "%.2f", totalG)) g")
                        .font(.system(size: 48, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("Massima del movimento: \(String(format: "%.2f", maxG)) g")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.brass)
                }
                .frame(maxWidth: .infinity)
                .card()

                VStack(spacing: 8) {
                    Text("Direzione dell'accelerazione").font(.footnote).foregroundStyle(.secondary)
                    GBall(ax: s.ax, ay: s.ay)
                        .frame(maxWidth: 260)
                }
                .frame(maxWidth: .infinity)
                .card()

                if history.count > 2 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ultimi secondi (g)").font(.footnote).foregroundStyle(.secondary)
                        Chart(history) { p in
                            LineMark(x: .value("t", p.id), y: .value("g", p.g))
                                .foregroundStyle(Theme.brass)
                        }
                        .chartXAxis(.hidden)
                        .chartYScale(domain: 0...max(1, (history.map { $0.g }.max() ?? 1) * 1.1))
                        .frame(height: 110)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Giroscopio (gradi al secondo)").font(.footnote).foregroundStyle(.secondary)
                    rotationBar("Asse X (inclinare avanti)", s.rx)
                    rotationBar("Asse Y (inclinare di lato)", s.ry)
                    rotationBar("Asse Z (girare su sé stesso)", s.rz)
                    Button("Azzera massima") { maxG = 0 }
                        .font(.footnote)
                }
                .card()
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Accelerometro e giroscopio")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
        .onChange(of: motion.sample.ax) { _, _ in
            maxG = max(maxG, userG)
            counter += 1
            history.append(Point(id: counter, g: userG))
            if history.count > 150 { history.removeFirst(history.count - 150) }
        }
    }

    private func rotationBar(_ title: String, _ radPerSec: Double) -> some View {
        let deg = radPerSec * 180 / .pi
        let fraction = max(-1, min(1, deg / 360))
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption)
                Spacer()
                Text("\(Int(deg.rounded()))°/s").font(.caption.monospacedDigit())
            }
            GeometryReader { geo in
                ZStack(alignment: .center) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(Theme.brass)
                        .frame(width: max(4, abs(fraction) * geo.size.width / 2))
                        .offset(x: fraction * geo.size.width / 4)
                }
            }
            .frame(height: 8)
        }
    }
}

struct GBall: View {
    let ax: Double
    let ay: Double

    var body: some View {
        SquareReader { s in
            let r = s / 2
            // 1 g = bordo del cerchio interno
            var dx = ax * r * 0.8
            var dy = -ay * r * 0.8
            let len = hypot(dx, dy)
            if len > r * 0.9 {
                dx = dx / len * r * 0.9
                dy = dy / len * r * 0.9
            }
            return ZStack {
                Circle().fill(Color.white.opacity(0.05))
                Circle().stroke(Color.white.opacity(0.2), lineWidth: 1)
                Circle().stroke(Color.white.opacity(0.2), lineWidth: 1).frame(width: r * 1.6, height: r * 1.6)
                Circle().stroke(Color.white.opacity(0.15), lineWidth: 1).frame(width: r * 0.8, height: r * 0.8)
                Rectangle().fill(Color.white.opacity(0.15)).frame(width: 1, height: s)
                Rectangle().fill(Color.white.opacity(0.15)).frame(width: s, height: 1)
                Circle().fill(Theme.brass).frame(width: r * 0.16, height: r * 0.16)
                    .offset(x: dx, y: dy)
                    .animation(.easeOut(duration: 0.08), value: dx)
            }
        }
    }
}
