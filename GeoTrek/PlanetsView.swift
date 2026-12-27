import SwiftUI

// MARK: - Elenco dei pianeti

struct PlanetsHubView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var date = Date()
    @State private var live = true
    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var lat: Double { sensors.location?.coordinate.latitude ?? 45.0 }
    private var lon: Double { sensors.location?.coordinate.longitude ?? 9.0 }

    var body: some View {
        let jd = Astro.julianDate(date)
        ScrollView {
            VStack(spacing: 14) {
                SolarSystemDiagram(jd: jd)
                    .card()

                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Ora reale", isOn: $live)
                        .tint(Theme.brass)
                        .onChange(of: live) { _, isLive in if isLive { date = Date() } }
                    if !live {
                        DatePicker("Data e ora", selection: $date)
                    }
                }
                .card()

                ForEach(Planet.allCases) { p in
                    NavigationLink {
                        PlanetDetailView(planet: p, lat: lat, lon: lon, date: date)
                    } label: {
                        row(p, jd: jd)
                    }
                    .buttonStyle(.plain)
                }

                Text("Posizioni calcolate con elementi orbitali semplificati (precisione di qualche primo d'arco). Altezze con rifrazione, senza parallasse.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Pianeti")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(timer) { _ in if live { date = Date() } }
    }

    private func row(_ p: Planet, jd: Double) -> some View {
        HStack(spacing: 14) {
            Text(p.glyph).font(.system(size: 30)).frame(width: 40).foregroundStyle(Theme.brass)
            VStack(alignment: .leading, spacing: 3) {
                Text(p.italian + (p.isDwarf ? " (pianeta nano)" : "")).font(.headline)
                if p == .earth {
                    Text("Il nostro pianeta").font(.caption).foregroundStyle(.secondary)
                } else {
                    let pos = Ephemeris.position(p, jd: jd)
                    let r = Astro.reading(p.rawValue, date: date, lat: lat, lon: lon)
                    Text("mag \(Geo.number(pos.magnitude, 1)) · \(Geo.number(pos.distanceAU, 2)) UA")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(r.apparentAlt > 0
                         ? "Sopra l'orizzonte · altezza \(Geo.number(r.apparentAlt, 0))° verso \(Geo.cardinal(r.azimuth))"
                         : "Sotto l'orizzonte")
                        .font(.caption)
                        .foregroundStyle(r.apparentAlt > 0 ? Theme.brass : Color.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.secondary)
        }
        .card()
    }
}

// MARK: - Pianta del Sistema solare

struct SolarSystemDiagram: View {
    let jd: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Il Sistema solare visto dall'alto").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let maxR = min(size.width, size.height) / 2 - 8
                let planets = Planet.allCases
                // raggio proporzionale alla radice dell'ordine, per far stare tutti i pianeti
                func radius(_ i: Int) -> CGFloat { maxR * CGFloat(0.16 + 0.84 * Double(i) / Double(planets.count - 1)) }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(.yellow))
                for (i, p) in planets.enumerated() {
                    let r = radius(i)
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                               with: .color(.white.opacity(0.12)), lineWidth: 0.7)
                    let h = Ephemeris.heliocentric(p, jd: jd)
                    let lon = atan2(h.y, h.x)
                    let pt = CGPoint(x: c.x + r * CGFloat(cos(lon)), y: c.y - r * CGFloat(sin(lon)))
                    let dot = p == .earth ? 4.5 : 3.5
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x - dot, y: pt.y - dot, width: dot * 2, height: dot * 2)),
                             with: .color(p == .earth ? Color.cyan : Theme.brass))
                    ctx.draw(Text(p.glyph).font(.system(size: 12)).foregroundColor(.white.opacity(0.9)),
                             at: CGPoint(x: pt.x, y: pt.y - 11))
                }
            }
            .frame(height: 280)
            Text("Le distanze non sono in scala: le orbite sono equispaziate. Le direzioni sono quelle reali (longitudine eliocentrica, il punto vernale è a destra).")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Scheda del pianeta

struct PlanetDetailView: View {
    let planet: Planet
    let lat: Double
    let lon: Double
    var date: Date = Date()
    @AppStorage("astrolabeTarget") private var astrolabeTarget = "sun"
    @AppStorage("sextantTarget") private var sextantTarget = "sun"
    @State private var message: String?
    @State private var riseSet: RiseSet?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(planet.italian).font(.system(size: 34, weight: .semibold, design: .serif))
                        Text(planet.glyph).font(.system(size: 28)).foregroundStyle(Theme.brass)
                    }
                    Text(planet.text.tagline).font(.subheadline).foregroundStyle(Theme.brass)
                    if planet.isDwarf {
                        Text("Pianeta nano dal 2006").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .card()

                if planet != .earth { positionCard }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Com'è").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Text(planet.text.description).font(.body)
                }
                .card()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Storia e nome").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Text(planet.text.history).font(.body)
                }
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Numeri essenziali").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(Array(planet.text.facts.enumerated()), id: \.offset) { _, f in
                        LabeledContent(f.label, value: f.value).font(.subheadline)
                    }
                }
                .card()

                if planet != .earth && planet != .pluto {
                    VStack(spacing: 10) {
                        Button {
                            astrolabeTarget = planet.rawValue
                            message = "Ora lo segui nell'astrolabio"
                        } label: {
                            Label("Seguilo nell'astrolabio", systemImage: "circle.hexagongrid").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            sextantTarget = planet.rawValue
                            message = "Impostato come bersaglio del sestante"
                        } label: {
                            Label("Usalo nel sestante", systemImage: "scope").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        if let m = message { Text(m).font(.caption).foregroundStyle(Theme.brass) }
                    }
                    .controlSize(.large)
                    .tint(Theme.brass)
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(planet.italian)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(planet.rawValue)-\(Int(date.timeIntervalSince1970 / 3600))") {
            guard planet != .earth else { return }
            let id = planet.rawValue
            let d = date, la = lat, lo = lon
            riseSet = await Task.detached(priority: .utility) { Astro.riseSet(id, date: d, lat: la, lon: lo) }.value
        }
    }

    private var positionCard: some View {
        let jd = Astro.julianDate(date)
        let pos = Ephemeris.position(planet, jd: jd)
        let r = Astro.reading(planet.rawValue, date: date, lat: lat, lon: lon)
        let sign = Zodiac.sign(of: pos.eclipticLongitude)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Dove si trova adesso").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            LabeledContent("Altezza sull'orizzonte", value: Geo.degMin(r.apparentAlt))
            LabeledContent("Direzione", value: "\(Int(r.azimuth.rounded()))° \(Geo.cardinal(r.azimuth))")
            Text(r.apparentAlt > 0 ? "È sopra l'orizzonte." : "È sotto l'orizzonte.")
                .font(.caption)
                .foregroundStyle(r.apparentAlt > 0 ? Theme.brass : Color.secondary)
            Divider().overlay(Color.white.opacity(0.1))
            LabeledContent("Ascensione retta", value: raString(pos.ra))
            LabeledContent("Declinazione", value: (pos.dec < 0 ? "−" : "+") + Geo.degMin(abs(pos.dec)))
            LabeledContent("Longitudine eclittica", value: "\(Geo.degMin(pos.eclipticLongitude)) · \(sign.name)")
            Divider().overlay(Color.white.opacity(0.1))
            LabeledContent("Distanza dalla Terra", value: "\(Geo.number(pos.distanceAU, 3)) UA")
            LabeledContent("Distanza dal Sole", value: "\(Geo.number(pos.sunDistanceAU, 3)) UA")
            LabeledContent("Elongazione", value: "\(Geo.number(abs(pos.elongation), 0))° \(pos.elongation >= 0 ? "a est" : "a ovest") del Sole")
            LabeledContent("Parte illuminata", value: "\(Int((pos.illumination * 100).rounded()))%")
            LabeledContent("Magnitudine", value: Geo.number(pos.magnitude, 1))
            LabeledContent("Diametro apparente", value: "\(Geo.number(pos.angularDiameter, 1))″")
            if let rs = riseSet {
                Divider().overlay(Color.white.opacity(0.1))
                if let t = rs.rise { LabeledContent("Sorge", value: t.formatted(date: .omitted, time: .shortened)) }
                if let t = rs.transit { LabeledContent("Culmina", value: t.formatted(date: .omitted, time: .shortened)) }
                if let t = rs.set { LabeledContent("Tramonta", value: t.formatted(date: .omitted, time: .shortened)) }
                if rs.rise == nil && rs.set == nil {
                    Text(rs.maxAltitude > 0 ? "Oggi non tramonta." : "Oggi non sorge.").font(.caption).foregroundStyle(.secondary)
                }
            }
            if planet == .saturn {
                Text("La magnitudine di Saturno non tiene conto degli anelli, che possono cambiarla di circa una magnitudine.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
        .card()
    }

    private func raString(_ deg: Double) -> String {
        let h = Geo.normalized(deg) / 15
        var hh = Int(h)
        var mm = (h - Double(hh)) * 60
        if mm >= 59.95 { hh = (hh + 1) % 24; mm = 0 }
        return "\(hh)h \(String(format: "%04.1f", mm))m"
    }
}
