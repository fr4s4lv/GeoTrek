import SwiftUI

// MARK: - Eventi del cielo: Stasera, Eventi, Meteore, ISS

struct SkyEventsHubView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State var tab: Int

    init(start: Int = 0) { _tab = State(initialValue: start) }

    var lat: Double { sensors.location?.coordinate.latitude ?? 45.0 }
    var lon: Double { sensors.location?.coordinate.longitude ?? 9.0 }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Sezione", selection: $tab) {
                Text("Stasera").tag(0)
                Text("Eventi").tag(1)
                Text("Meteore").tag(2)
                Text("ISS").tag(3)
            }
            .pickerStyle(.segmented)
            .padding([.horizontal, .top])
            ScrollView {
                VStack(spacing: 14) {
                    switch tab {
                    case 0: TonightSection(lat: lat, lon: lon)
                    case 1: EventsSection(lat: lat, lon: lon)
                    case 2: MeteorSection()
                    default: ISSSection(lat: lat, lon: lon)
                    }
                }
                .padding()
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Eventi del cielo")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private func hm(_ d: Date?) -> String {
    guard let d else { return "–" }
    return d.formatted(date: .omitted, time: .shortened)
}

private func compass(_ az: Double) -> String { "\(Geo.cardinal(az)) \(Int(az.rounded()))°" }

// MARK: Stasera

private struct TonightItem: Identifiable {
    let id = UUID()
    let symbol: String
    let title: String
    let detail: String
}

private struct TonightSection: View {
    let lat: Double
    let lon: Double
    @State private var sunset: Date?
    @State private var dusk: Date?
    @State private var planets: [TonightItem] = []
    @State private var extras: [TonightItem] = []
    @State private var moonLine = ""
    @State private var moonDetail = ""
    @State private var loaded = false

    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 8) {
                Text("Stasera").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                HStack {
                    Label("Tramonto \(hm(sunset))", systemImage: "sunset.fill")
                    Spacer()
                    Label("Buio dalle \(hm(dusk))", systemImage: "moon.stars")
                }
                .font(.subheadline)
                Divider().overlay(Color.white.opacity(0.08))
                Label(moonLine, systemImage: "moon.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brass)
                Text(moonDetail).font(.caption).foregroundStyle(.secondary)
            }
            .card()
            if !loaded {
                ProgressView().frame(maxWidth: .infinity).card()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pianeti visibili").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    if planets.isEmpty {
                        Text("Nessun pianeta luminoso ben visibile in questo momento.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(planets) { p in item(p) }
                    Text("Valutati un'ora dopo il tramonto.").font(.caption2).foregroundStyle(.secondary)
                }
                .card()
                if !extras.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Da non perdere").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        ForEach(extras) { e in item(e) }
                    }
                    .card()
                }
            }
        }
        .task(id: "\(Int(lat * 10))-\(Int(lon * 10))") { await load() }
    }

    private func item(_ i: TonightItem) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: i.symbol).foregroundStyle(Theme.brass).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(i.title).font(.subheadline.weight(.semibold))
                Text(i.detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    @MainActor
    private func load() async {
        let la = lat, lo = lon
        let now = Date()
        let result = await Task.detached(priority: .userInitiated) { () -> (Date?, Date?, [TonightItem], [TonightItem], String, String) in
            let sun = Astro.riseSet("sun", date: now, lat: la, lon: lo)
            let setT = sun.set
            let evening = (setT ?? now).addingTimeInterval(3600)
            let ref = max(evening, now)
            let jd = Astro.julianDate(ref)
            var dusk: Date?
            var t = setT ?? now
            let lim = t.addingTimeInterval(4 * 3600)
            while t < lim {
                let j = Astro.julianDate(t)
                let s = Astro.sun(j)
                if Astro.horizontal(ra: s.ra, dec: s.dec, jd: j, lat: la, lon: lo).alt < -12 { dusk = t; break }
                t = t.addingTimeInterval(300)
            }
            var pl: [TonightItem] = []
            for p in [Planet.mercury, .venus, .mars, .jupiter, .saturn] {
                let pos = Ephemeris.position(p, jd: jd)
                let h = Astro.horizontal(ra: pos.ra, dec: pos.dec, jd: jd, lat: la, lon: lo)
                if h.alt > 8 && abs(pos.elongation) > 12 {
                    pl.append(TonightItem(symbol: "circle.fill", title: p.italian,
                        detail: "altezza \(Int(h.alt.rounded()))° verso \(compass(h.az)), magnitudine \(Geo.number(pos.magnitude, 1))"))
                }
            }
            let ms = MoonMath.state(ref)
            let mrs = Astro.riseSet("moon", date: now, lat: la, lon: lo)
            let line = "\(ms.name), \(Int((ms.illumination * 100).rounded()))%"
            var detail = "Sorge \(hm(mrs.rise)), tramonta \(hm(mrs.set))."
            detail += ms.illumination > 0.6 ? " Cielo chiaro: meglio per la Luna che per le stelle deboli." : " Buone condizioni per le stelle deboli."
            var ex: [TonightItem] = []
            for sh in MeteorShowers.all {
                let peak = sh.nextPeak(after: now)
                let days = peak.timeIntervalSince(now) / 86400
                if days < 3 {
                    let ml = MeteorShowers.moonLight(at: peak)
                    ex.append(TonightItem(symbol: "sparkle", title: sh.name,
                        detail: "massimo \(peak.formatted(.dateTime.day().month(.wide))), fino a \(sh.zhr) meteore all'ora. \(MeteorShowers.moonNote(ml))."))
                }
            }
            for c in ConjunctionFinder.upcoming(from: now, days: 3) where c.elongation > 15 {
                ex.append(TonightItem(symbol: "arrow.triangle.merge", title: "\(c.title) vicine",
                    detail: "\(c.date.formatted(.dateTime.weekday(.wide).day().month())): separazione di circa \(Geo.number(c.separation, 1))°"))
            }
            return (setT, dusk, pl, ex, line, detail)
        }.value
        sunset = result.0; dusk = result.1; planets = result.2; extras = result.3
        moonLine = result.4; moonDetail = result.5
        if let tle = await SatelliteTracker.fetchISS() {
            let passes = await Task.detached { SatelliteTracker.passes(tle, from: now, days: 1, lat: la, lon: lo) }.value
            if let p = passes.first(where: { $0.visible }) {
                extras.append(TonightItem(symbol: "airplane", title: "Stazione Spaziale Internazionale",
                    detail: "alle \(hm(p.peak)), altezza massima \(Int(p.maxElevation.rounded()))°, da \(compass(p.riseAzimuth)) a \(compass(p.setAzimuth))"))
            }
        }
        loaded = true
    }
}

// MARK: Eventi (eclissi e congiunzioni)

private struct EventsSection: View {
    let lat: Double
    let lon: Double
    @State private var eclipses: [SkyEclipse] = []
    @State private var conj: [SkyConjunction] = []
    @State private var loaded = false

    var body: some View {
        Group {
            if !loaded {
                ProgressView("Calcolo degli eventi…").frame(maxWidth: .infinity).card()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Eclissi").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(eclipses.prefix(10)) { e in
                        VStack(alignment: .leading, spacing: 2) {
                            Label(e.title, systemImage: e.kind == .solar ? "sun.max.fill" : "moon.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.brass)
                            Text(e.date.formatted(.dateTime.weekday(.wide).day().month(.wide).year().hour().minute()))
                                .font(.caption)
                            if let v = e.visibleHere {
                                Text(v ? "La Luna è sopra l'orizzonte nel tuo luogo al momento del massimo." : "Non visibile dal tuo luogo: la Luna è sotto l'orizzonte.")
                                    .font(.caption2).foregroundStyle(.secondary)
                            } else {
                                Text("La visibilità dipende dal luogo (fascia di totalità o di parzialità sulla Terra).")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        Divider().overlay(Color.white.opacity(0.08))
                    }
                    Text("Date calcolate al momento dell'allineamento: il massimo reale cade entro pochi minuti. Il tipo è una stima e nei casi al limite può differire dagli annunci ufficiali. Per osservare il Sole servono filtri omologati.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .card()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Congiunzioni dei prossimi mesi").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(conj) { c in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.title).font(.subheadline.weight(.semibold))
                                Text("\(c.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())) · \(c.visibleNote)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Geo.number(c.separation, 1))°").font(.subheadline.monospacedDigit())
                        }
                    }
                    if conj.isEmpty { Text("Nessun avvicinamento stretto in vista.").font(.subheadline).foregroundStyle(.secondary) }
                    Text("Separazione minima tra i due astri, in gradi. Sono mostrati i pianeti luminosi e la Luna.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .card()
            }
        }
        .task(id: "\(Int(lat))-\(Int(lon))") {
            let la = lat, lo = lon
            let r = await Task.detached(priority: .userInitiated) {
                (EclipseFinder.upcoming(from: Date(), years: 6, lat: la, lon: lo),
                 ConjunctionFinder.upcoming(from: Date(), days: 240))
            }.value
            eclipses = r.0; conj = r.1; loaded = true
        }
    }
}

// MARK: Meteore

private struct MeteorSection: View {
    var body: some View {
        let now = Date()
        let list = MeteorShowers.all.map { ($0, $0.nextPeak(after: now)) }.sorted { $0.1 < $1.1 }
        VStack(spacing: 14) {
            ForEach(list, id: \.0.id) { sh, peak in
                let ml = MeteorShowers.moonLight(at: peak)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(sh.name).font(.headline)
                        Spacer()
                        Text(peak.formatted(.dateTime.day().month(.wide).year())).font(.subheadline).foregroundStyle(Theme.brass)
                    }
                    Text("Fino a \(sh.zhr) meteore all'ora · radiante in direzione di \(Geo.number(sh.ra / 15, 1)) h, \(Int(sh.dec))°")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Origine: \(sh.parent).").font(.caption).foregroundStyle(.secondary)
                    Text(sh.note).font(.subheadline)
                    Label("\(MeteorShowers.moonNote(ml)) (Luna al \(Int((ml * 100).rounded()))%)", systemImage: "moon")
                        .font(.caption)
                }
                .card()
            }
            Text("Il massimo può variare di un giorno da un anno all'altro. Si osservano a occhio nudo, in un luogo buio, dopo mezzanotte, guardando il cielo intero e non solo il radiante.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

// MARK: ISS

private struct ISSSection: View {
    let lat: Double
    let lon: Double
    @State private var tle: TLE?
    @State private var passes: [SatellitePass] = []
    @State private var state = 0     // 0 carico, 1 pronto, 2 senza dati

    var body: some View {
        Group {
            if state == 0 {
                ProgressView("Recupero degli elementi orbitali…").frame(maxWidth: .infinity).card()
            } else if state == 2 {
                Text("Per calcolare i passaggi servono gli elementi orbitali della ISS: connettersi a Internet almeno una volta.")
                    .font(.subheadline).foregroundStyle(.secondary).card()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Passaggi della ISS nei prossimi 5 giorni").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    if passes.isEmpty { Text("Nessun passaggio sopra i 10° di altezza.").font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(passes) { p in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(p.peak.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))).font(.subheadline.weight(.semibold))
                                Spacer()
                                Label(p.visible ? "Visibile" : "Non visibile", systemImage: p.visible ? "eye" : "eye.slash")
                                    .font(.caption).foregroundStyle(p.visible ? Theme.brass : .secondary)
                            }
                            Text("Sorge \(hm(p.rise)) da \(compass(p.riseAzimuth)) · massimo \(hm(p.peak)), altezza \(Int(p.maxElevation.rounded()))° · tramonta \(hm(p.set)) verso \(compass(p.setAzimuth))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Divider().overlay(Color.white.opacity(0.08))
                    }
                    Text("«Visibile» significa: la ISS è illuminata dal Sole mentre tu sei al buio (Sole sotto −6°). Appare come una stella molto luminosa che si muove senza lampeggiare.")
                        .font(.caption2).foregroundStyle(.secondary)
                    if let t = tle {
                        Text("Elementi orbitali: CelesTrak, aggiornati il \(t.fetched.formatted(date: .abbreviated, time: .shortened)). La precisione cala di qualche decina di secondi al giorno; l'orario può spostarsi dopo un innalzamento d'orbita.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .card()
            }
        }
        .task(id: "\(Int(lat))-\(Int(lon))") {
            guard let t = await SatelliteTracker.fetchISS() else { state = 2; return }
            tle = t
            let la = lat, lo = lon
            passes = await Task.detached(priority: .userInitiated) {
                SatelliteTracker.passes(t, from: Date(), days: 5, lat: la, lon: lo)
            }.value
            state = 1
        }
    }
}
