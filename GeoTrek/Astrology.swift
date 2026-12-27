import Foundation

// MARK: - Segni zodiacali

struct ZodiacSign: Identifiable {
    let index: Int
    let name: String
    let glyph: String
    let element: String
    let modality: String
    let ruler: String
    var id: Int { index }
}

enum Zodiac {
    static let signs: [ZodiacSign] = [
        ZodiacSign(index: 0, name: "Ariete", glyph: "♈\u{FE0E}", element: "fuoco", modality: "cardinale", ruler: "Marte"),
        ZodiacSign(index: 1, name: "Toro", glyph: "♉\u{FE0E}", element: "terra", modality: "fisso", ruler: "Venere"),
        ZodiacSign(index: 2, name: "Gemelli", glyph: "♊\u{FE0E}", element: "aria", modality: "mutevole", ruler: "Mercurio"),
        ZodiacSign(index: 3, name: "Cancro", glyph: "♋\u{FE0E}", element: "acqua", modality: "cardinale", ruler: "Luna"),
        ZodiacSign(index: 4, name: "Leone", glyph: "♌\u{FE0E}", element: "fuoco", modality: "fisso", ruler: "Sole"),
        ZodiacSign(index: 5, name: "Vergine", glyph: "♍\u{FE0E}", element: "terra", modality: "mutevole", ruler: "Mercurio"),
        ZodiacSign(index: 6, name: "Bilancia", glyph: "♎\u{FE0E}", element: "aria", modality: "cardinale", ruler: "Venere"),
        ZodiacSign(index: 7, name: "Scorpione", glyph: "♏\u{FE0E}", element: "acqua", modality: "fisso", ruler: "Marte (e Plutone)"),
        ZodiacSign(index: 8, name: "Sagittario", glyph: "♐\u{FE0E}", element: "fuoco", modality: "mutevole", ruler: "Giove"),
        ZodiacSign(index: 9, name: "Capricorno", glyph: "♑\u{FE0E}", element: "terra", modality: "cardinale", ruler: "Saturno"),
        ZodiacSign(index: 10, name: "Acquario", glyph: "♒\u{FE0E}", element: "aria", modality: "fisso", ruler: "Saturno (e Urano)"),
        ZodiacSign(index: 11, name: "Pesci", glyph: "♓\u{FE0E}", element: "acqua", modality: "mutevole", ruler: "Giove (e Nettuno)")
    ]

    static func sign(of longitude: Double) -> ZodiacSign {
        signs[min(11, Int(Geo.normalized(longitude) / 30))]
    }

    static func degreeInSign(_ longitude: Double) -> Double {
        Geo.normalized(longitude).truncatingRemainder(dividingBy: 30)
    }

    /// Per esempio «12° 34′ Leone».
    static func format(_ longitude: Double) -> String {
        let d = degreeInSign(longitude)
        var deg = Int(d)
        var min = Int(((d - Double(deg)) * 60).rounded())
        if min == 60 { deg += 1; min = 0 }
        var s = sign(of: longitude)
        if deg == 30 { deg = 0; s = signs[(s.index + 1) % 12] }
        return "\(deg)° \(String(format: "%02d", min))′ \(s.name)"
    }
}

// MARK: - Corpi del tema

enum ChartBody: String, CaseIterable, Identifiable {
    case sun, moon, mercury, venus, mars, jupiter, saturn, uranus, neptune, pluto, node

    var id: String { rawValue }

    var name: String {
        switch self {
        case .sun: return "Sole"
        case .moon: return "Luna"
        case .node: return "Nodo lunare medio"
        default: return planet?.italian ?? rawValue
        }
    }

    var glyph: String {
        switch self {
        case .sun: return "☉"
        case .moon: return "☽"
        case .node: return "☊"
        default: return planet?.glyph ?? "?"
        }
    }

    var planet: Planet? {
        switch self {
        case .mercury: return .mercury
        case .venus: return .venus
        case .mars: return .mars
        case .jupiter: return .jupiter
        case .saturn: return .saturn
        case .uranus: return .uranus
        case .neptune: return .neptune
        case .pluto: return .pluto
        default: return nil
        }
    }
}

enum HouseSystem: Int, CaseIterable, Identifiable {
    case placidus, equal, whole, porphyry
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .placidus: return "Placidus"
        case .equal: return "Case uguali"
        case .whole: return "Segno intero"
        case .porphyry: return "Porfirio"
        }
    }
}

struct ChartPoint: Identifiable {
    let body: ChartBody
    let longitude: Double
    let retrograde: Bool
    let house: Int
    var id: String { body.rawValue }
}

struct ChartAspect: Identifiable {
    let a: ChartBody
    let b: ChartBody
    let name: String
    let angle: Double
    let orb: Double
    var id: String { "\(a.rawValue)-\(b.rawValue)-\(name)" }
}

struct NatalChart {
    let date: Date
    let lat: Double
    let lon: Double
    let system: HouseSystem
    let fellBack: Bool           // true se Placidus non è calcolabile a questa latitudine
    let ascendant: Double
    let midheaven: Double
    let cusps: [Double]          // 12 cuspidi: case 1…12
    let points: [ChartPoint]
    let aspects: [ChartAspect]

    var descendant: Double { Geo.normalized(ascendant + 180) }
    var imumCoeli: Double { Geo.normalized(midheaven + 180) }
    func point(_ b: ChartBody) -> ChartPoint? { points.first { $0.body == b } }
}

// MARK: - Calcolo

enum Astrology {
    private static let rad = Double.pi / 180

    static func obliquity(jd: Double) -> Double {
        let t = (jd - 2451545.0) / 36525
        return 23.439291 - 0.0130042 * t
    }

    private static func eclipticLongitude(ra: Double, dec: Double, eps: Double) -> Double {
        let a = ra * rad, d = dec * rad, e = eps * rad
        return Geo.normalized(atan2(sin(a) * cos(e) + tan(d) * sin(e), cos(a)) / rad)
    }

    static func longitude(of body: ChartBody, jd: Double) -> Double {
        switch body {
        case .sun:
            let s = Astro.sun(jd)
            return eclipticLongitude(ra: s.ra, dec: s.dec, eps: obliquity(jd: jd))
        case .moon:
            let m = Astro.moon(jd)
            return eclipticLongitude(ra: m.ra, dec: m.dec, eps: obliquity(jd: jd))
        case .node:
            let t = (jd - 2451545.0) / 36525
            return Geo.normalized(125.04452 - 1934.136261 * t + 0.0020708 * t * t)
        default:
            return Ephemeris.position(body.planet!, jd: jd).eclipticLongitude
        }
    }

    /// Ascendente e Medio Cielo (gradi di longitudine eclittica) dal tempo siderale locale.
    static func angles(ramc: Double, lat: Double, eps: Double) -> (asc: Double, mc: Double) {
        let th = ramc * rad, e = eps * rad, phi = lat * rad
        let asc = atan2(cos(th), -(sin(th) * cos(e) + tan(phi) * sin(e))) / rad
        let mc = atan2(sin(th), cos(th) * cos(e)) / rad
        return (Geo.normalized(asc), Geo.normalized(mc))
    }

    private static func placidusCusp(ramc: Double, lat: Double, eps: Double, base: Double, coef: Double) -> Double? {
        let phi = lat * rad, e = eps * rad
        var r = ramc + base
        for _ in 0..<40 {
            let rr = r * rad
            let lam = atan2(sin(rr), cos(rr) * cos(e))
            let dec = asin(sin(e) * sin(lam))
            let x = tan(phi) * tan(dec)
            if abs(x) >= 1 { return nil }
            let a = asin(x) / rad
            let next = ramc + base + coef * a
            if abs(next - r) < 1e-8 { r = next; break }
            r = next
        }
        let rr = r * rad
        return Geo.normalized(atan2(sin(rr), cos(rr) * cos(e)) / rad)
    }

    static func cusps(system: HouseSystem, ramc: Double, lat: Double, eps: Double,
                      asc: Double, mc: Double) -> (cusps: [Double], fellBack: Bool) {
        func equal() -> [Double] { (0..<12).map { Geo.normalized(asc + Double($0) * 30) } }
        func whole() -> [Double] {
            let start = (asc / 30).rounded(.down) * 30
            return (0..<12).map { Geo.normalized(start + Double($0) * 30) }
        }
        func porphyry() -> [Double] {
            let ic = Geo.normalized(mc + 180)
            let dsc = Geo.normalized(asc + 180)
            func arc(_ from: Double, _ to: Double) -> Double { Geo.normalized(to - from) }
            let a1 = arc(asc, ic), a2 = arc(ic, dsc), a3 = arc(dsc, mc), a4 = arc(mc, asc)
            var c = [Double](repeating: 0, count: 12)
            c[0] = asc
            c[1] = Geo.normalized(asc + a1 / 3)
            c[2] = Geo.normalized(asc + 2 * a1 / 3)
            c[3] = ic
            c[4] = Geo.normalized(ic + a2 / 3)
            c[5] = Geo.normalized(ic + 2 * a2 / 3)
            c[6] = dsc
            c[7] = Geo.normalized(dsc + a3 / 3)
            c[8] = Geo.normalized(dsc + 2 * a3 / 3)
            c[9] = mc
            c[10] = Geo.normalized(mc + a4 / 3)
            c[11] = Geo.normalized(mc + 2 * a4 / 3)
            return c
        }
        switch system {
        case .equal: return (equal(), false)
        case .whole: return (whole(), false)
        case .porphyry: return (porphyry(), false)
        case .placidus:
            guard let c11 = placidusCusp(ramc: ramc, lat: lat, eps: eps, base: 30, coef: 1.0 / 3),
                  let c12 = placidusCusp(ramc: ramc, lat: lat, eps: eps, base: 60, coef: 2.0 / 3),
                  let c2 = placidusCusp(ramc: ramc, lat: lat, eps: eps, base: 120, coef: 2.0 / 3),
                  let c3 = placidusCusp(ramc: ramc, lat: lat, eps: eps, base: 150, coef: 1.0 / 3) else {
                return (porphyry(), true)
            }
            var c = [Double](repeating: 0, count: 12)
            c[0] = asc
            c[1] = c2
            c[2] = c3
            c[3] = Geo.normalized(mc + 180)
            c[4] = Geo.normalized(c11 + 180)
            c[5] = Geo.normalized(c12 + 180)
            c[6] = Geo.normalized(asc + 180)
            c[7] = Geo.normalized(c2 + 180)
            c[8] = Geo.normalized(c3 + 180)
            c[9] = mc
            c[10] = c11
            c[11] = c12
            return (c, false)
        }
    }

    static func house(of longitude: Double, cusps: [Double]) -> Int {
        let l = Geo.normalized(longitude)
        for i in 0..<12 {
            let start = cusps[i]
            let end = cusps[(i + 1) % 12]
            let span = Geo.normalized(end - start)
            let off = Geo.normalized(l - start)
            if off < (span == 0 ? 360 : span) { return i + 1 }
        }
        return 1
    }

    static func chart(date: Date, lat: Double, lon: Double, system: HouseSystem) -> NatalChart {
        let jd = Astro.julianDate(date)
        let eps = obliquity(jd: jd)
        let ramc = Geo.normalized(Astro.gmst(jd) + lon)
        let ang = angles(ramc: ramc, lat: lat, eps: eps)
        let houses = cusps(system: system, ramc: ramc, lat: lat, eps: eps, asc: ang.asc, mc: ang.mc)

        var points: [ChartPoint] = []
        for b in ChartBody.allCases {
            let l = longitude(of: b, jd: jd)
            var retro = false
            switch b {
            case .sun, .moon: break
            case .node: retro = true
            default:
                let before = longitude(of: b, jd: jd - 0.5)
                let after = longitude(of: b, jd: jd + 0.5)
                retro = Geo.wrap180(after - before) < 0
            }
            points.append(ChartPoint(body: b, longitude: l, retrograde: retro, house: house(of: l, cusps: houses.cusps)))
        }

        let defs: [(String, Double, Double)] = [("congiunzione", 0, 8), ("sestile", 60, 4), ("quadrato", 90, 6), ("trigono", 120, 6), ("opposizione", 180, 8)]
        var aspects: [ChartAspect] = []
        let list = points.filter { $0.body != .node }
        for i in 0..<list.count {
            for j in (i + 1)..<list.count {
                let d = abs(Geo.wrap180(list[i].longitude - list[j].longitude))
                for (name, angle, orb) in defs {
                    let off = abs(d - angle)
                    if off <= orb {
                        aspects.append(ChartAspect(a: list[i].body, b: list[j].body, name: name, angle: angle, orb: off))
                    }
                }
            }
        }
        aspects.sort { $0.orb < $1.orb }
        return NatalChart(date: date, lat: lat, lon: lon, system: system, fellBack: houses.fellBack, ascendant: ang.asc, midheaven: ang.mc,
                     cusps: houses.cusps, points: points, aspects: aspects)
    }

    static let houseThemes: [String] = [
        "la persona, l'aspetto, l'inizio",
        "i beni, le risorse, i valori",
        "comunicazione, fratelli, spostamenti brevi",
        "casa, famiglia, radici",
        "creatività, svago, figli",
        "lavoro quotidiano, salute",
        "relazioni, partner, soci",
        "trasformazioni, risorse comuni",
        "viaggi lunghi, studi, filosofia",
        "carriera, ruolo pubblico",
        "amici, progetti, speranze",
        "isolamento, inconscio, ciò che è nascosto"
    ]
}
