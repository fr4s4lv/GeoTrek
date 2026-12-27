import Foundation

extension Geo {
    /// Gradi e primi, per esempio 42° 17.3′.
    static func degMin(_ v: Double) -> String {
        let sign = v < 0 ? "−" : ""
        let a = abs(v)
        var d = Int(a)
        var m = (a - Double(d)) * 60
        if m >= 59.95 { d += 1; m = 0 }
        return "\(sign)\(d)° \(String(format: "%04.1f", m))′"
    }

    /// Porta un angolo nell'intervallo −180…+180.
    static func wrap180(_ d: Double) -> Double {
        var v = normalized(d)
        if v > 180 { v -= 360 }
        return v
    }
}

struct Star: Identifiable {
    let id: String
    let name: String
    let ra: Double      // gradi, J2000
    let dec: Double     // gradi, J2000
    let mag: Double
}

struct SkyObject: Identifiable, Hashable {
    let id: String
    let name: String
}

struct SkyReading {
    var ra: Double
    var dec: Double
    var geoAlt: Double          // altezza geocentrica, senza rifrazione
    var topoAlt: Double         // altezza topocentrica (con parallasse)
    var apparentAlt: Double     // altezza apparente (con rifrazione)
    var azimuth: Double
    var hourAngle: Double       // −180…+180, positivo a ovest
    var parallax: Double        // gradi (solo Luna, altrimenti ~0)
}

struct SightResult {
    var object: SkyObject
    var date: Date
    var measured: Double        // Hs letta dal sensore
    var indexCorrection: Double
    var refraction: Double
    var parallax: Double
    var observed: Double        // Ho
    var computed: Double        // Hc dalla posizione stimata
    var azimuth: Double
    var interceptNM: Double     // positivo = verso l'astro
    var latitudeFromNoon: Double?
    var spread: Double
}

struct RiseSet {
    var rise: Date?
    var set: Date?
    var transit: Date?
    var maxAltitude: Double
}

enum Astro {
    static let rad = Double.pi / 180

    // MARK: Catalogo (le stelle più luminose per sestante e altri strumenti)

    /// Stelle fino alla magnitudine 3, ordinate per luminosità. L'elenco completo è in StarCatalog.
    static let stars: [Star] = StarCatalog.all
        .filter { $0.mag <= 3.0 }
        .sorted { $0.mag < $1.mag }
        .map { Star(id: $0.id, name: $0.name, ra: $0.ra, dec: $0.dec, mag: $0.mag) }

    static let objects: [SkyObject] = {
        var list: [SkyObject] = [SkyObject(id: "sun", name: "Sole"), SkyObject(id: "moon", name: "Luna")]
        for p in [Planet.venus, .mars, .jupiter, .saturn, .mercury] { list.append(SkyObject(id: p.rawValue, name: p.italian)) }
        for s in stars { list.append(SkyObject(id: s.id, name: s.name)) }
        return list
    }()

    static func name(of id: String) -> String {
        if id == "sun" { return "Sole" }
        if id == "moon" { return "Luna" }
        if let planet = Planet(rawValue: id) { return planet.italian }
        return StarCatalog.byID[id]?.name ?? id
    }

    // MARK: Tempo

    static func julianDate(_ d: Date) -> Double {
        d.timeIntervalSince1970 / 86400 + 2440587.5
    }

    /// Tempo siderale medio di Greenwich, in gradi.
    static func gmst(_ jd: Double) -> Double {
        let d = jd - 2451545.0
        let t = d / 36525
        return Geo.normalized(280.46061837 + 360.98564736629 * d + 0.000387933 * t * t - t * t * t / 38710000)
    }

    // MARK: Posizioni

    static func sun(_ jd: Double) -> (ra: Double, dec: Double) {
        let n = jd - 2451545.0
        let l = Geo.normalized(280.460 + 0.9856474 * n)
        let g = Geo.normalized(357.528 + 0.9856003 * n) * rad
        let lambda = (l + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
        let eps = (23.439 - 0.0000004 * n) * rad
        let ra = atan2(cos(eps) * sin(lambda), cos(lambda)) / rad
        let dec = asin(sin(eps) * sin(lambda)) / rad
        return (Geo.normalized(ra), dec)
    }

    static func moon(_ jd: Double) -> (ra: Double, dec: Double, parallax: Double) {
        let t = (jd - 2451545.0) / 36525
        func s(_ a: Double, _ b: Double) -> Double { sin((a + b * t) * rad) }
        func c(_ a: Double, _ b: Double) -> Double { cos((a + b * t) * rad) }

        var lamDeg: Double = 218.32 + 481267.881 * t
        lamDeg += 6.29 * s(135.0, 477198.87)
        lamDeg -= 1.27 * s(259.3, -413335.36)
        lamDeg += 0.66 * s(235.7, 890534.22)
        lamDeg += 0.21 * s(269.9, 954397.70)
        lamDeg -= 0.19 * s(357.5, 35999.05)
        lamDeg -= 0.11 * s(186.5, 966404.05)

        var betaDeg: Double = 5.13 * s(93.3, 483202.02)
        betaDeg += 0.28 * s(228.2, 960400.89)
        betaDeg -= 0.28 * s(318.3, 6003.15)
        betaDeg -= 0.17 * s(217.6, -407332.21)

        var par: Double = 0.9508
        par += 0.0518 * c(135.0, 477198.87)
        par += 0.0095 * c(259.3, -413335.36)
        par += 0.0078 * c(235.7, 890534.22)
        par += 0.0028 * c(269.9, 954397.70)

        let lam = lamDeg * rad
        let beta = betaDeg * rad
        let eps = (23.439 - 0.0130 * t) * rad
        let x = cos(beta) * cos(lam)
        let y = cos(eps) * cos(beta) * sin(lam) - sin(eps) * sin(beta)
        let z = sin(eps) * cos(beta) * sin(lam) + cos(eps) * sin(beta)
        return (Geo.normalized(atan2(y, x) / rad), asin(max(-1, min(1, z))) / rad, par)
    }

    /// Coordinate di una stella alla data, con la precessione approssimata.
    static func starPosition(ra: Double, dec: Double, jd: Double) -> (ra: Double, dec: Double) {
        let years = (jd - 2451545.0) / 365.25
        let a = ra * rad
        let d = dec * rad
        let dRa = (46.1 + 20.04 * sin(a) * tan(d)) / 3600 * years
        let dDec = 20.04 * cos(a) / 3600 * years
        return (Geo.normalized(ra + dRa), dec + dDec)
    }

    static func starPosition(_ s: Star, jd: Double) -> (ra: Double, dec: Double) {
        starPosition(ra: s.ra, dec: s.dec, jd: jd)
    }

    static func eclipticPoint(_ lambdaDeg: Double) -> (ra: Double, dec: Double) {
        let eps = 23.439 * rad
        let l = lambdaDeg * rad
        let ra = atan2(cos(eps) * sin(l), cos(l)) / rad
        let dec = asin(sin(eps) * sin(l)) / rad
        return (Geo.normalized(ra), dec)
    }

    // MARK: Conversioni

    static func equatorial(of id: String, jd: Double) -> (ra: Double, dec: Double, parallax: Double) {
        switch id {
        case "sun":
            let p = sun(jd)
            return (p.ra, p.dec, 0.0024)
        case "moon":
            return moon(jd)
        default:
            if let planet = Planet(rawValue: id), planet != .earth {
                let jdPos = Ephemeris.position(planet, jd: jd)
                return (jdPos.ra, jdPos.dec, 0)
            }
            if let s = StarCatalog.byID[id] {
                let p = starPosition(ra: s.ra, dec: s.dec, jd: jd)
                return (p.ra, p.dec, 0)
            }
            return (0, 0, 0)
        }
    }

    static func horizontal(ra: Double, dec: Double, jd: Double, lat: Double, lon: Double) -> (alt: Double, az: Double, ha: Double) {
        let lst = gmst(jd) + lon
        let h = (lst - ra) * rad
        let p = lat * rad
        let d = dec * rad
        let sinAlt = sin(p) * sin(d) + cos(p) * cos(d) * cos(h)
        let alt = asin(max(-1, min(1, sinAlt)))
        let az = atan2(sin(h), cos(h) * sin(p) - tan(d) * cos(p)) / rad + 180
        return (alt / rad, Geo.normalized(az), Geo.wrap180(lst - ra))
    }

    /// Da altezza/azimut (dal nord) a declinazione e angolo orario.
    static func equatorialFromHorizontal(alt: Double, az: Double, lat: Double) -> (dec: Double, hourAngle: Double) {
        let h = alt * rad
        let a = az * rad
        let p = lat * rad
        let sinDec = sin(p) * sin(h) + cos(p) * cos(h) * cos(a)
        let dec = asin(max(-1, min(1, sinDec)))
        let sinH = -sin(a) * cos(h)
        let cosH = sin(h) * cos(p) - cos(h) * sin(p) * cos(a)
        return (dec / rad, atan2(sinH, cosH) / rad)
    }

    // MARK: Rifrazione

    /// Da altezza vera ad altezza apparente (Bennett), in gradi da aggiungere.
    static func refractionToApparent(_ trueAlt: Double) -> Double {
        guard trueAlt > -1 else { return 0 }
        let r = 1 / tan((trueAlt + 7.31 / (trueAlt + 4.4)) * rad)
        return r / 60
    }

    /// Da altezza osservata ad altezza vera (Saemundsson), in gradi da sottrarre.
    static func refractionToTrue(_ observed: Double) -> Double {
        guard observed > -1 else { return 0 }
        let r = 1.02 / tan((observed + 10.3 / (observed + 5.11)) * rad)
        return r / 60
    }

    // MARK: Letture

    static func reading(_ id: String, date: Date, lat: Double, lon: Double) -> SkyReading {
        let jd = julianDate(date)
        let e = equatorial(of: id, jd: jd)
        let h = horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon)
        let topo = h.alt - e.parallax * cos(h.alt * rad)
        let apparent = topo + refractionToApparent(topo)
        return SkyReading(ra: e.ra, dec: e.dec, geoAlt: h.alt, topoAlt: topo, apparentAlt: apparent,
                          azimuth: h.az, hourAngle: h.ha, parallax: e.parallax)
    }

    /// Riduzione di un'osservazione: da altezza misurata a retta d'altezza.
    static func reduceSight(measured: Double, indexCorrection: Double, spread: Double, object: SkyObject,
                            date: Date, lat: Double, lon: Double) -> SightResult {
        let apparent = measured - indexCorrection
        let refr = refractionToTrue(apparent)
        let r = reading(object.id, date: date, lat: lat, lon: lon)
        let parallax = r.parallax * cos(apparent * rad)
        let ho = apparent - refr + parallax
        let hc = r.geoAlt
        var latNoon: Double?
        if object.id == "sun", abs(r.hourAngle) < 5 {
            let z = 90 - ho
            latNoon = cos(r.azimuth * rad) > 0 ? r.dec - z : r.dec + z
        }
        return SightResult(object: object, date: date, measured: measured, indexCorrection: indexCorrection,
                           refraction: refr, parallax: parallax, observed: ho, computed: hc, azimuth: r.azimuth,
                           interceptNM: (ho - hc) * 60, latitudeFromNoon: latNoon, spread: spread)
    }

    /// Alba, tramonto e culminazione nel giorno locale della data indicata.
    static func riseSet(_ id: String, date: Date, lat: Double, lon: Double) -> RiseSet {
        let start = Calendar.current.startOfDay(for: date)
        let threshold: Double
        switch id {
        case "sun": threshold = -0.833
        case "moon": threshold = 0.125
        default: threshold = -0.567
        }
        var rise: Date?
        var set: Date?
        var transit: Date?
        var maxAlt = -90.0
        var prev: Double?
        for minute in 0...1440 {
            let t = start.addingTimeInterval(Double(minute) * 60)
            let jd = julianDate(t)
            let e = equatorial(of: id, jd: jd)
            let alt = horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon).alt
            if alt > maxAlt {
                maxAlt = alt
                transit = t
            }
            if let p = prev {
                if p < threshold && alt >= threshold && rise == nil { rise = t }
                if p >= threshold && alt < threshold && set == nil { set = t }
            }
            prev = alt
        }
        if maxAlt < threshold { transit = nil }
        return RiseSet(rise: rise, set: set, transit: transit, maxAltitude: maxAlt)
    }
}
