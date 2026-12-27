import SwiftUI

/// Meridiana: mostra dove cade l'ombra di un bastone verticale e dove si trova il Nord, usando solo il Sole.
struct SundialView: View {
    @EnvironmentObject private var sensors: SensorManager
    @AppStorage("sundialRotate") private var rotate = true
    @State private var noon: Date?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let l = sensors.location {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        dialCard(l.coordinate.latitude, l.coordinate.longitude, context.date)
                    }
                    Toggle("Ruota il quadrante con la bussola", isOn: $rotate)
                        .tint(Theme.brass)
                        .card()
                    noonCard(l.coordinate.latitude)
                } else {
                    Text("In attesa del segnale GPS…")
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)
                }
                methodsCard
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Meridiana")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: sensors.location == nil) { await computeNoon() }
    }

    private func computeNoon() async {
        guard let l = sensors.location else { return }
        let lat = l.coordinate.latitude
        let lon = l.coordinate.longitude
        let result = await Task.detached(priority: .utility) {
            Astro.riseSet("sun", date: Date(), lat: lat, lon: lon).transit
        }.value
        noon = result
    }

    // MARK: Quadrante

    private func point(_ c: CGPoint, _ r: CGFloat, _ degrees: Double) -> CGPoint {
        let a = degrees * Double.pi / 180
        return CGPoint(x: c.x + r * CGFloat(sin(a)), y: c.y - r * CGFloat(cos(a)))
    }

    private func dialCard(_ lat: Double, _ lon: Double, _ date: Date) -> some View {
        let jd = Astro.julianDate(date)
        let e = Astro.equatorial(of: "sun", jd: jd)
        let h = Astro.horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon)
        let turn = (rotate && sensors.hasHeading) ? sensors.headingUnwrapped : 0
        let up = h.alt > 0.5
        let ratio = up ? min(6.0, 1.0 / tan(h.alt * Double.pi / 180)) : 0
        return VStack(spacing: 10) {
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2 - 18
                let ring = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                ctx.fill(ring, with: .color(Color.white.opacity(0.05)))
                ctx.stroke(ring, with: .color(Theme.brass.opacity(0.7)), lineWidth: 2)
                // tacche ogni 15°, più lunghe sui punti cardinali
                for k in 0..<24 {
                    let deg = Double(k) * 15 - turn
                    let long = k % 6 == 0
                    var tick = Path()
                    tick.move(to: point(c, r, deg))
                    tick.addLine(to: point(c, r - (long ? 14 : 7), deg))
                    ctx.stroke(tick, with: .color(Color.white.opacity(long ? 0.7 : 0.35)), lineWidth: long ? 2 : 1)
                }
                let names: [(String, Double)] = [("N", 0), ("E", 90), ("S", 180), ("O", 270)]
                for item in names {
                    let label = Text(item.0).font(.headline).foregroundStyle(item.0 == "N" ? Theme.signal : Color.white)
                    ctx.draw(label, at: point(c, r + 10, item.1 - turn))
                }
                // direzione del Sole
                if up {
                    let sun = point(c, r * 0.82, h.az - turn)
                    var ray = Path()
                    ray.move(to: c)
                    ray.addLine(to: sun)
                    ctx.stroke(ray, with: .color(Theme.brass.opacity(0.4)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    let disc = Path(ellipseIn: CGRect(x: sun.x - 11, y: sun.y - 11, width: 22, height: 22))
                    ctx.fill(disc, with: .color(Theme.brass))
                    // ombra del bastone (alto 0,25 raggi)
                    let length = min(r * 0.95, r * 0.25 * CGFloat(ratio))
                    let tip = point(c, length, h.az + 180 - turn)
                    var shadow = Path()
                    shadow.move(to: c)
                    shadow.addLine(to: tip)
                    ctx.stroke(shadow, with: .color(Color.white.opacity(0.9)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                }
                let stick = Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12))
                ctx.fill(stick, with: .color(Theme.signal))
            }
            .frame(height: 300)
            if up {
                Text("Il Sole è a \(Geo.number(h.az))° (\(Geo.cardinal(h.az))), alto \(Geo.number(h.alt, 1))°")
                    .font(.subheadline)
                Text("L'ombra di un bastone verticale è lunga \(Geo.number(ratio, 1)) volte il bastone e punta verso \(Geo.cardinal(h.az + 180)).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("Il Sole è sotto l'orizzonte: la meridiana funziona solo di giorno.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if rotate && !sensors.hasHeading {
                Text("Bussola non disponibile: il Nord è in alto.").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    // MARK: Mezzogiorno

    private func noonCard(_ lat: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Mezzogiorno solare").font(.footnote).foregroundStyle(.secondary)
            if let n = noon {
                Text(n.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text("A quest'ora l'ombra è la più corta e indica il \(lat >= 0 ? "Nord" : "Sud") esatto (nord geografico).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Il Sole non culmina sopra l'orizzonte oggi.").foregroundStyle(.secondary)
            }
        }
        .card()
    }

    // MARK: Metodi

    private var methodsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Orientarsi senza bussola").font(.footnote).foregroundStyle(.secondary)
            method("Metodo dell'ombra",
                   "Pianta un bastone verticale e segna la punta dell'ombra. Aspetta 15 minuti e segna di nuovo: la linea tra i due segni va da Ovest (il primo) a Est (il secondo). Il Nord è a sinistra guardando verso Est.")
            method("Con l'orologio (emisfero nord)",
                   "Tieni l'orologio piano e punta la lancetta delle ore verso il Sole. A metà strada tra la lancetta e le 12 c'è il Sud. Con l'ora legale usa le 13 al posto delle 12.")
            method("Con l'orologio (emisfero sud)",
                   "Punta le 12 verso il Sole: a metà strada tra le 12 e la lancetta delle ore c'è il Nord.")
        }
        .card()
    }

    private func method(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(text).font(.caption).foregroundStyle(.secondary)
        }
    }
}
