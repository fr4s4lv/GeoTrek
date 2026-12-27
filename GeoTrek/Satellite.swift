import Foundation

// MARK: - Stazione Spaziale Internazionale (passaggi)
// Elementi orbitali (TLE) da CelesTrak, scaricati quando c'è rete e conservati sul dispositivo.
// Il calcolo usa gli elementi medi con la precessione dovuta all'appiattimento terrestre (J2) e il decadimento
// orbitale: basta per prevedere i passaggi dei prossimi giorni (errore di qualche decina di secondi al
// primo giorno, che cresce con l'età dei dati). Non è un SGP4 completo.

struct TLE: Codable, Equatable {
    var name: String
    var line1: String
    var line2: String
    var fetched: Date

    var inclination: Double { Double(line2.sub(8, 16)) ?? 51.6 }
    var raan: Double { Double(line2.sub(17, 25)) ?? 0 }
    var eccentricity: Double { Double("0." + line2.sub(26, 33).trimmingCharacters(in: .whitespaces)) ?? 0 }
    var argPerigee: Double { Double(line2.sub(34, 42)) ?? 0 }
    var meanAnomaly: Double { Double(line2.sub(43, 51)) ?? 0 }
    var meanMotion: Double { Double(line2.sub(52, 63)) ?? 15.5 }          // giri al giorno
    var ndot2: Double { Double(line1.sub(33, 43).trimmingCharacters(in: .whitespaces)) ?? 0 }

    /// Data di riferimento (epoca) degli elementi.
    var epoch: Date? {
        guard let yy = Int(line1.sub(18, 20)), let day = Double(line1.sub(20, 32)) else { return nil }
        let year = yy < 57 ? 2000 + yy : 1900 + yy
        var c = DateComponents(); c.year = year; c.month = 1; c.day = 1
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        guard let start = cal.date(from: c) else { return nil }
        return start.addingTimeInterval((day - 1) * 86400)
    }

    static func parse(_ text: String) -> TLE? {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let i1 = lines.firstIndex(where: { $0.hasPrefix("1 ") && $0.count >= 60 }),
              i1 + 1 < lines.count, lines[i1 + 1].hasPrefix("2 "), lines[i1 + 1].count >= 60 else { return nil }
        let name = i1 > 0 ? lines[i1 - 1] : "ISS (ZARYA)"
        return TLE(name: name, line1: lines[i1], line2: lines[i1 + 1], fetched: Date())
    }
}

private extension String {
    /// Sottostringa per posizioni di colonna (inizio incluso, fine esclusa), sicura.
    func sub(_ a: Int, _ b: Int) -> String {
        let chars = Array(self)
        guard a < chars.count else { return "" }
        return String(chars[a..<min(b, chars.count)])
    }
}

struct SatellitePass: Identifiable {
    let id = UUID()
    let rise: Date
    let peak: Date
    let set: Date
    let maxElevation: Double
    let riseAzimuth: Double
    let peakAzimuth: Double
    let setAzimuth: Double
    let visible: Bool          // illuminata dal Sole mentre l'osservatore è al buio
}

enum SatelliteTracker {
    private static let mu = 398600.4418
    private static let re = 6378.137
    private static let j2 = 1.08262668e-3
    private static let rad = Double.pi / 180

    /// Elementi medi pronti per la propagazione.
    struct Model {
        let tle: TLE
        let epochJD: Double
        let a: Double          // km
        let e: Double
        let i: Double
        let raan0: Double, w0: Double, m0: Double
        let raanRate: Double, wRate: Double, mRate: Double   // rad/min
        let ndot2: Double

        init?(_ tle: TLE) {
            guard let ep = tle.epoch else { return nil }
            self.tle = tle
            epochJD = Astro.julianDate(ep)
            e = tle.eccentricity
            i = tle.inclination * rad
            raan0 = tle.raan * rad; w0 = tle.argPerigee * rad; m0 = tle.meanAnomaly * rad
            ndot2 = tle.ndot2
            let ke = 0.0743669161
            let k2 = 0.5 * 1.082616e-3
            let n0 = tle.meanMotion * 2 * Double.pi / 1440
            let ci = cos(i)
            let a1 = pow(ke / n0, 2.0 / 3.0)
            let d1 = 1.5 * k2 * (3 * ci * ci - 1) / (a1 * a1 * pow(1 - e * e, 1.5))
            let a0 = a1 * (1 - d1 / 3 - d1 * d1 - 134.0 / 81.0 * d1 * d1 * d1)
            let d0 = 1.5 * k2 * (3 * ci * ci - 1) / (a0 * a0 * pow(1 - e * e, 1.5))
            let nn = n0 / (1 + d0)
            let aa = a0 / (1 - d0)
            a = aa * SatelliteTracker.re
            let p = a * (1 - e * e)
            let f = pow(SatelliteTracker.re / p, 2)
            raanRate = -1.5 * SatelliteTracker.j2 * f * nn * ci
            wRate = 0.75 * SatelliteTracker.j2 * f * nn * (5 * ci * ci - 1)
            mRate = nn * (1 + 0.75 * SatelliteTracker.j2 * f * sqrt(1 - e * e) * (3 * ci * ci - 1))
        }

        /// Posizione nel sistema equatoriale inerziale (km), al giorno giuliano dato.
        func eci(jd: Double) -> (x: Double, y: Double, z: Double) {
            let tmin = (jd - epochJD) * 1440
            let om = raan0 + raanRate * tmin
            let w = w0 + wRate * tmin
            let m = m0 + mRate * tmin + 2 * Double.pi * ndot2 * pow(tmin / 1440, 2)
            var ea = m
            for _ in 0..<12 { ea -= (ea - e * sin(ea) - m) / (1 - e * cos(ea)) }
            let x = a * (cos(ea) - e)
            let y = a * sqrt(1 - e * e) * sin(ea)
            let cO = cos(om), sO = sin(om), cw = cos(w), sw = sin(w), ci = cos(i), si = sin(i)
            return ((cO * cw - sO * sw * ci) * x + (-cO * sw - sO * cw * ci) * y,
                    (sO * cw + cO * sw * ci) * x + (-sO * sw + cO * cw * ci) * y,
                    (sw * si) * x + (cw * si) * y)
        }
    }

    struct Look { var elevation: Double; var azimuth: Double; var range: Double }

    /// Altezza e azimut del satellite visti dall'osservatore.
    static func look(_ model: Model, jd: Double, lat: Double, lon: Double, altitudeKm: Double = 0) -> Look {
        let s = model.eci(jd: jd)
        let theta = Astro.gmst(jd) * rad
        // ECI -> ECEF
        let xe = cos(theta) * s.x + sin(theta) * s.y
        let ye = -sin(theta) * s.x + cos(theta) * s.y
        let ze = s.z
        // osservatore (WGS84)
        let f = 1 / 298.257223563
        let e2 = f * (2 - f)
        let phi = lat * rad, lam = lon * rad
        let n = re / sqrt(1 - e2 * sin(phi) * sin(phi))
        let ox = (n + altitudeKm) * cos(phi) * cos(lam)
        let oy = (n + altitudeKm) * cos(phi) * sin(lam)
        let oz = (n * (1 - e2) + altitudeKm) * sin(phi)
        let dx = xe - ox, dy = ye - oy, dz = ze - oz
        let east = -sin(lam) * dx + cos(lam) * dy
        let north = -sin(phi) * cos(lam) * dx - sin(phi) * sin(lam) * dy + cos(phi) * dz
        let up = cos(phi) * cos(lam) * dx + cos(phi) * sin(lam) * dy + sin(phi) * dz
        let range = sqrt(dx * dx + dy * dy + dz * dz)
        return Look(elevation: asin(max(-1, min(1, up / range))) / rad,
                    azimuth: Geo.normalized(atan2(east, north) / rad), range: range)
    }

    /// Il satellite è illuminato dal Sole (ombra cilindrica della Terra)?
    private static func sunlit(_ model: Model, jd: Double) -> Bool {
        let s = model.eci(jd: jd)
        let sun = Astro.sun(jd)
        let ra = sun.ra * rad, dec = sun.dec * rad
        let u = (x: cos(dec) * cos(ra), y: cos(dec) * sin(ra), z: sin(dec))
        let along = s.x * u.x + s.y * u.y + s.z * u.z
        if along > 0 { return true }
        let r2 = s.x * s.x + s.y * s.y + s.z * s.z
        return r2 - along * along > re * re
    }

    /// Passaggi nei prossimi `days` giorni con altezza massima almeno `minElevation`.
    static func passes(_ tle: TLE, from start: Date, days: Double = 5, lat: Double, lon: Double,
                       minElevation: Double = 10) -> [SatellitePass] {
        guard let model = Model(tle) else { return [] }
        let jd0 = Astro.julianDate(start)
        let step = 20.0 / 86400
        let total = Int(days * 86400 / 20)
        var out: [SatellitePass] = []
        var inPass = false
        var riseJD = 0.0, riseAz = 0.0
        var peakJD = 0.0, peakEl = -90.0, peakAz = 0.0
        var lit = false
        var prev = look(model, jd: jd0, lat: lat, lon: lon)
        func toDate(_ jd: Double) -> Date { Date(timeIntervalSince1970: (jd - 2440587.5) * 86400) }
        for k in 1...total {
            let jd = jd0 + Double(k) * step
            let l = look(model, jd: jd, lat: lat, lon: lon)
            if !inPass && l.elevation > 0 && prev.elevation <= 0 {
                inPass = true; riseJD = jd; riseAz = l.azimuth
                peakJD = jd; peakEl = l.elevation; peakAz = l.azimuth; lit = false
            }
            if inPass {
                if l.elevation > peakEl { peakEl = l.elevation; peakJD = jd; peakAz = l.azimuth }
                let sunAlt = Astro.horizontal(ra: Astro.sun(jd).ra, dec: Astro.sun(jd).dec, jd: jd, lat: lat, lon: lon).alt
                if l.elevation > 0, sunAlt < -6, sunlit(model, jd: jd) { lit = true }
                if l.elevation <= 0 {
                    if peakEl >= minElevation {
                        out.append(SatellitePass(rise: toDate(riseJD), peak: toDate(peakJD), set: toDate(jd),
                                                 maxElevation: peakEl, riseAzimuth: riseAz, peakAzimuth: peakAz,
                                                 setAzimuth: l.azimuth, visible: lit))
                    }
                    inPass = false
                }
            }
            prev = l
        }
        return out
    }

    // MARK: Elementi orbitali: rete e memoria

    private static let key = "issTLE"

    static func cached() -> TLE? {
        guard let d = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(TLE.self, from: d)
    }

    /// Scarica gli elementi aggiornati; se non c'è rete restituisce quelli salvati.
    static func fetchISS() async -> TLE? {
        if let c = cached(), Date().timeIntervalSince(c.fetched) < 6 * 3600 { return c }
        guard let url = URL(string: "https://celestrak.org/NORAD/elements/gp.php?CATNR=25544&FORMAT=TLE") else { return cached() }
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("GeoTrek/1.0 (app personale non commerciale)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let text = String(data: data, encoding: .utf8), var t = TLE.parse(text) {
                t.fetched = Date()
                if let enc = try? JSONEncoder().encode(t) { UserDefaults.standard.set(enc, forKey: key) }
                return t
            }
        } catch {}
        return cached()
    }
}
