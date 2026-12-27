import Foundation

// MARK: - Eclissi, congiunzioni e sciami meteorici

/// Posizione della Luna con più termini di Astro.moon (serie di Meeus), per le eclissi.
enum PreciseMoon {
    private static let rad = Double.pi / 180

    /// Longitudine e latitudine eclittiche (gradi) e parallasse orizzontale (gradi).
    static func ecliptic(_ jd: Double) -> (lon: Double, lat: Double, parallax: Double) {
        let t = (jd - 2451545.0) / 36525
        let d = (297.8502 + 445267.1115 * t) * rad
        let m = (357.5291 + 35999.0503 * t) * rad
        let mp = (134.9634 + 477198.8676 * t) * rad
        let f = (93.2721 + 483202.0175 * t) * rad
        var lon: Double = 218.3165 + 481267.8813 * t
        lon += 6.288774 * sin(mp) + 1.274027 * sin(2 * d - mp) + 0.658314 * sin(2 * d)
        lon += 0.213618 * sin(2 * mp) - 0.185116 * sin(m) - 0.114332 * sin(2 * f)
        lon += 0.058793 * sin(2 * d - 2 * mp) + 0.057066 * sin(2 * d - m - mp) + 0.053322 * sin(2 * d + mp)
        lon += 0.045758 * sin(2 * d - m) - 0.040923 * sin(m - mp) - 0.034720 * sin(d) - 0.030383 * sin(m + mp)
        var lat: Double = 5.128122 * sin(f) + 0.280602 * sin(mp + f) + 0.277693 * sin(mp - f)
        lat += 0.173238 * sin(2 * d - f) + 0.055413 * sin(2 * d + f - mp) + 0.046272 * sin(2 * d - f - mp)
        lat += 0.032573 * sin(2 * d + f) + 0.017198 * sin(2 * mp + f) + 0.009266 * sin(2 * d + mp - f)
        lat += 0.008823 * sin(2 * mp - f) + 0.008247 * sin(2 * d - m - f) + 0.004324 * sin(2 * d - 2 * mp - f)
        var par: Double = 0.9508 + 0.0518 * cos(mp) + 0.0095 * cos(2 * d - mp)
        par += 0.0078 * cos(2 * d) + 0.0028 * cos(2 * mp)
        return (Geo.normalized(lon), lat, par)
    }

    static func sunLongitude(_ jd: Double) -> Double {
        let n = jd - 2451545.0
        let l = Geo.normalized(280.460 + 0.9856474 * n)
        let g = Geo.normalized(357.528 + 0.9856003 * n) * rad
        return Geo.normalized(l + 1.915 * sin(g) + 0.020 * sin(2 * g))
    }

    static func sunAnomaly(_ jd: Double) -> Double {
        Geo.normalized(357.528 + 0.9856003 * (jd - 2451545.0)) * rad
    }

    static func elongation(_ jd: Double) -> Double {
        Geo.normalized(ecliptic(jd).lon - sunLongitude(jd))
    }
}

struct SkyEclipse: Identifiable {
    enum Kind { case solar, lunar }
    let id: Int
    let kind: Kind
    let date: Date
    let type: String          // «totale», «anulare», «parziale», «penombrale»
    let gamma: Double         // distanza dall'asse dell'ombra, in raggi terrestri (circa)
    var visibleHere: Bool?    // solo eclissi di Luna: la Luna è sopra l'orizzonte?

    var title: String { kind == .solar ? "Eclissi di Sole \(type)" : "Eclissi di Luna \(type)" }
}

enum EclipseFinder {
    private static let rad = Double.pi / 180

    /// Prossime eclissi a partire da `start`, entro `years` anni. Le date sono quelle dell'allineamento
    /// (il massimo reale cade entro poche decine di minuti). Il tipo è una stima, con margine di errore
    /// nei casi al limite.
    static func upcoming(from start: Date, years: Int = 6, lat: Double, lon: Double) -> [SkyEclipse] {
        var out: [SkyEclipse] = []
        let jd0 = Astro.julianDate(start)
        let end = jd0 + 365.25 * Double(years)
        for target in [0.0, 180.0] {
            var jd = jd0
            var prev = Geo.wrap180(PreciseMoon.elongation(jd) - target)
            while jd < end {
                let next = jd + 0.25
                let cur = Geo.wrap180(PreciseMoon.elongation(next) - target)
                if prev < 0 && cur >= 0 && abs(prev) < 30 {
                    var lo = jd, hi = next
                    for _ in 0..<26 {
                        let mid = (lo + hi) / 2
                        if Geo.wrap180(PreciseMoon.elongation(mid) - target) < 0 { lo = mid } else { hi = mid }
                    }
                    if let e = classify(jd: hi, solar: target == 0, lat: lat, lon: lon) { out.append(e) }
                }
                prev = cur
                jd = next
            }
        }
        out.sort { $0.date < $1.date }
        return out.enumerated().map { i, e in
            SkyEclipse(id: i, kind: e.kind, date: e.date, type: e.type, gamma: e.gamma, visibleHere: e.visibleHere)
        }
    }

    private static func classify(jd: Double, solar: Bool, lat: Double, lon: Double) -> SkyEclipse? {
        let m = PreciseMoon.ecliptic(jd)
        let beta = abs(m.lat)
        let par = m.parallax
        let sunR = 0.2666 * (1 + 0.0167 * cos(PreciseMoon.sunAnomaly(jd)))
        let moonR = 0.2725 * par
        let date = Date(timeIntervalSince1970: (jd - 2440587.5) * 86400)
        let gamma = (m.lat >= 0 ? 1 : -1) * beta / par
        if solar {
            guard beta < par * 1.2725 + 0.2642 else { return nil }
            let central = abs(gamma) < 0.995
            let type = central ? (moonR > sunR ? "totale" : "anulare") : "parziale"
            return SkyEclipse(id: 0, kind: .solar, date: date, type: type, gamma: gamma, visibleHere: nil)
        } else {
            let penumbra = 1.02 * (par + 0.0024 + sunR)
            let umbra = 1.02 * (par + 0.0024 - sunR)
            guard beta < penumbra + moonR else { return nil }
            let type: String
            if beta < umbra - moonR { type = "totale" }
            else if beta < umbra + moonR { type = "parziale" }
            else { type = "penombrale" }
            let moon = Astro.moon(jd)
            let h = Astro.horizontal(ra: moon.ra, dec: moon.dec, jd: jd, lat: lat, lon: lon)
            return SkyEclipse(id: 0, kind: .lunar, date: date, type: type, gamma: gamma, visibleHere: h.alt > 0)
        }
    }
}

// MARK: - Congiunzioni

struct SkyConjunction: Identifiable {
    let id: Int
    let date: Date
    let a: String
    let b: String
    let separation: Double      // gradi
    let elongation: Double      // distanza dal Sole, gradi: sotto 15° è difficile da osservare

    var title: String { "\(a) e \(b)" }
    var visibleNote: String { elongation < 15 ? "troppo vicina al Sole" : "osservabile" }
}

enum ConjunctionFinder {
    private struct Body { let id: String; let name: String }
    private static let bodies = [Body(id: "moon", name: "Luna"), Body(id: "mercury", name: "Mercurio"),
                                 Body(id: "venus", name: "Venere"), Body(id: "mars", name: "Marte"),
                                 Body(id: "jupiter", name: "Giove"), Body(id: "saturn", name: "Saturno")]

    private static func separation(_ a: (ra: Double, dec: Double), _ b: (ra: Double, dec: Double)) -> Double {
        let r = Double.pi / 180
        let c = sin(a.dec * r) * sin(b.dec * r) + cos(a.dec * r) * cos(b.dec * r) * cos((a.ra - b.ra) * r)
        return acos(max(-1, min(1, c))) / r
    }

    /// Avvicinamenti stretti entro `days` giorni: pianeti tra loro (sotto 3°) e Luna–pianeta (sotto 4°).
    static func upcoming(from start: Date, days: Int = 240) -> [SkyConjunction] {
        let step = 3.0 / 24
        let jd0 = Astro.julianDate(start)
        let n = Int(Double(days) / step)
        var series: [[(ra: Double, dec: Double)]] = Array(repeating: [], count: bodies.count)
        var sunSep: [[Double]] = Array(repeating: [], count: bodies.count)
        for k in 0...n {
            let jd = jd0 + Double(k) * step
            let sun = Astro.sun(jd)
            for (i, b) in bodies.enumerated() {
                let p = Astro.equatorial(of: b.id, jd: jd)
                series[i].append((p.ra, p.dec))
                sunSep[i].append(separation((p.ra, p.dec), sun))
            }
        }
        var out: [SkyConjunction] = []
        for i in 0..<bodies.count {
            for j in (i + 1)..<bodies.count {
                let limit: Double = (i == 0) ? 4.0 : 3.0
                var seps: [Double] = []
                for k in 0...n { seps.append(separation(series[i][k], series[j][k])) }
                guard n >= 2 else { continue }
                for k in 1..<n where seps[k] <= seps[k - 1] && seps[k] < seps[k + 1] && seps[k] < limit {
                    // affinamento: passi di 10 minuti nelle 3 ore attorno al minimo
                    var bestJD = jd0 + Double(k) * step
                    var best = seps[k]
                    for q in -18...18 {
                        let jd = jd0 + Double(k) * step + Double(q) / 144
                        let pa = Astro.equatorial(of: bodies[i].id, jd: jd)
                        let pb = Astro.equatorial(of: bodies[j].id, jd: jd)
                        let sp = separation((pa.ra, pa.dec), (pb.ra, pb.dec))
                        if sp < best { best = sp; bestJD = jd }
                    }
                    guard best < limit else { continue }
                    let date = Date(timeIntervalSince1970: (bestJD - 2440587.5) * 86400)
                    let el = min(sunSep[i][k], sunSep[j][k])
                    out.append(SkyConjunction(id: 0, date: date, a: bodies[i].name, b: bodies[j].name,
                                              separation: best, elongation: el))
                }
            }
        }
        out.sort { $0.date < $1.date }
        return out.enumerated().map { i, c in
            SkyConjunction(id: i, date: c.date, a: c.a, b: c.b, separation: c.separation, elongation: c.elongation)
        }
    }
}

// MARK: - Sciami meteorici

struct MeteorShower: Identifiable {
    let id: String
    let name: String
    let month: Int
    let day: Int            // giorno del massimo (può variare di un giorno da un anno all'altro)
    let zhr: Int            // meteore all'ora in condizioni ideali
    let ra: Double          // radiante, gradi
    let dec: Double
    let parent: String
    let note: String

    func peak(year: Int) -> Date? {
        var c = DateComponents(year: year, month: month, day: day, hour: 3)
        c.timeZone = TimeZone.current
        return Calendar.current.date(from: c)
    }

    /// Prossimo massimo a partire da una data (anche oggi).
    func nextPeak(after d: Date) -> Date {
        let y = Calendar.current.component(.year, from: d)
        let cal = Calendar.current
        let today = cal.startOfDay(for: d)
        if let p = peak(year: y), cal.startOfDay(for: p) >= today { return p }
        return peak(year: y + 1) ?? d
    }
}

enum MeteorShowers {
    static let all: [MeteorShower] = [
        MeteorShower(id: "qua", name: "Quadrantidi", month: 1, day: 3, zhr: 80, ra: 230, dec: 49,
                     parent: "asteroide 2003 EH1", note: "Picco breve, di poche ore: conta molto l'orario."),
        MeteorShower(id: "lir", name: "Liridi", month: 4, day: 22, zhr: 18, ra: 271, dec: 34,
                     parent: "cometa Thatcher", note: "Attività modesta, con qualche bolide improvviso."),
        MeteorShower(id: "eta", name: "Eta Aquaridi", month: 5, day: 6, zhr: 50, ra: 338, dec: -1,
                     parent: "cometa di Halley", note: "Meglio dall'emisfero sud; in Italia si osservano poco prima dell'alba."),
        MeteorShower(id: "sda", name: "Delta Aquaridi sud", month: 7, day: 30, zhr: 25, ra: 340, dec: -16,
                     parent: "cometa 96P/Machholz", note: "Meteore deboli e lente, per un cielo molto buio."),
        MeteorShower(id: "per", name: "Perseidi", month: 8, day: 12, zhr: 100, ra: 48, dec: 58,
                     parent: "cometa Swift-Tuttle", note: "Le «lacrime di San Lorenzo»: lo sciame più popolare dell'estate."),
        MeteorShower(id: "dra", name: "Draconidi", month: 10, day: 8, zhr: 10, ra: 262, dec: 54,
                     parent: "cometa Giacobini-Zinner", note: "Di solito debole, ma in certi anni dà vere tempeste di meteore. Si vede in prima serata."),
        MeteorShower(id: "ori", name: "Orionidi", month: 10, day: 21, zhr: 20, ra: 95, dec: 16,
                     parent: "cometa di Halley", note: "Meteore veloci, con scie persistenti."),
        MeteorShower(id: "tau", name: "Tauridi sud", month: 11, day: 5, zhr: 5, ra: 52, dec: 14,
                     parent: "cometa Encke", note: "Poche ma lente e spesso brillanti: bolidi spettacolari."),
        MeteorShower(id: "leo", name: "Leonidi", month: 11, day: 17, zhr: 15, ra: 152, dec: 22,
                     parent: "cometa Tempel-Tuttle", note: "Meteore molto veloci; ogni 33 anni circa possono dare tempeste."),
        MeteorShower(id: "gem", name: "Geminidi", month: 12, day: 14, zhr: 150, ra: 112, dec: 33,
                     parent: "asteroide 3200 Phaethon", note: "Il più ricco dell'anno: visibile dalla sera, con molte meteore luminose."),
        MeteorShower(id: "urs", name: "Ursidi", month: 12, day: 22, zhr: 10, ra: 217, dec: 76,
                     parent: "cometa Tuttle", note: "Sciame di fine anno, visibile tutta la notte nel Nord.")
    ]

    /// Disturbo della Luna al massimo: illuminazione 0…1.
    static func moonLight(at date: Date) -> Double { MoonMath.state(date).illumination }

    static func moonNote(_ illumination: Double) -> String {
        switch illumination {
        case ..<0.25: return "Luna quasi assente: condizioni ottime"
        case ..<0.6: return "Luna presente ma tollerabile"
        default: return "Luna molto luminosa: vedrai solo le meteore più brillanti"
        }
    }
}
