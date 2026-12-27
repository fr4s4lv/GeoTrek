import SwiftUI
import CoreLocation

// MARK: - Calcoli

/// Alba, tramonto, crepuscolo civile e Luna di un giorno, nel fuso orario del luogo scelto.
struct AlmanacSky {
    var sunrise: Date?
    var sunset: Date?
    var noon: Date?
    var dawn: Date?          // inizio crepuscolo civile
    var dusk: Date?          // fine crepuscolo civile
    var moonrise: Date?
    var moonset: Date?
    var dayLength: TimeInterval
    var nightLength: TimeInterval
    var previousDayLength: TimeInterval
    var maxAltitude: Double
    var alwaysUp: Bool
    var alwaysDown: Bool
}

enum AlmanacCalc {
    // MARK: Giorno e notte

    private struct Crossings {
        var rise: Date?
        var set: Date?
    }

    private static func sunAltitudes(start: Date, minutes: Int, lat: Double, lon: Double) -> [Double] {
        var out: [Double] = []
        out.reserveCapacity(minutes + 1)
        for m in 0...minutes {
            let t = start.addingTimeInterval(Double(m) * 60)
            let jd = Astro.julianDate(t)
            let e = Astro.equatorial(of: "sun", jd: jd)
            out.append(Astro.horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon).alt)
        }
        return out
    }

    private static func crossings(_ alts: [Double], start: Date, threshold: Double) -> Crossings {
        var c = Crossings()
        if alts.count < 2 { return c }
        for i in 1..<alts.count {
            let p = alts[i - 1]
            let a = alts[i]
            let t = start.addingTimeInterval(Double(i) * 60)
            if p < threshold && a >= threshold && c.rise == nil { c.rise = t }
            if p >= threshold && a < threshold && c.set == nil { c.set = t }
        }
        return c
    }

    private static func length(_ cr: Crossings, alts: [Double], start: Date, total: TimeInterval) -> TimeInterval {
        if let r = cr.rise, let s = cr.set {
            if s > r { return s.timeIntervalSince(r) }
            return total - r.timeIntervalSince(s)
        }
        if let r = cr.rise { return max(0, total - r.timeIntervalSince(start)) }
        if let s = cr.set { return max(0, s.timeIntervalSince(start)) }
        return (alts.max() ?? -90) > -0.833 ? total : 0
    }

    static func compute(start: Date, end: Date, previousStart: Date, lat: Double, lon: Double) -> AlmanacSky {
        let total = end.timeIntervalSince(start)
        let minutes = max(60, Int(total / 60))
        let alts = sunAltitudes(start: start, minutes: minutes, lat: lat, lon: lon)
        let horizon = crossings(alts, start: start, threshold: -0.833)
        let civil = crossings(alts, start: start, threshold: -6)

        var maxAlt = -90.0
        var noonIndex = 0
        for (i, a) in alts.enumerated() where a > maxAlt {
            maxAlt = a
            noonIndex = i
        }
        let dayLen = length(horizon, alts: alts, start: start, total: total)

        // giorno precedente (per la differenza di durata)
        let prevTotal = start.timeIntervalSince(previousStart)
        let prevMinutes = max(60, Int(prevTotal / 60))
        let prevAlts = sunAltitudes(start: previousStart, minutes: prevMinutes, lat: lat, lon: lon)
        let prevCross = crossings(prevAlts, start: previousStart, threshold: -0.833)
        let prevLen = length(prevCross, alts: prevAlts, start: previousStart, total: prevTotal)

        // Luna
        var moonRise: Date?
        var moonSet: Date?
        var prev: Double?
        for m in 0...minutes {
            let t = start.addingTimeInterval(Double(m) * 60)
            let jd = Astro.julianDate(t)
            let e = Astro.equatorial(of: "moon", jd: jd)
            let alt = Astro.horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon).alt
            if let p = prev {
                if p < 0.125 && alt >= 0.125 && moonRise == nil { moonRise = t }
                if p >= 0.125 && alt < 0.125 && moonSet == nil { moonSet = t }
            }
            prev = alt
        }

        return AlmanacSky(sunrise: horizon.rise, sunset: horizon.set,
                          noon: maxAlt > -0.833 ? start.addingTimeInterval(Double(noonIndex) * 60) : nil,
                          dawn: civil.rise, dusk: civil.set,
                          moonrise: moonRise, moonset: moonSet,
                          dayLength: dayLen, nightLength: max(0, total - dayLen),
                          previousDayLength: prevLen, maxAltitude: maxAlt,
                          alwaysUp: horizon.rise == nil && horizon.set == nil && maxAlt > -0.833,
                          alwaysDown: horizon.rise == nil && horizon.set == nil && maxAlt <= -0.833)
    }

    // MARK: Stagioni

    private static func signedDifference(_ x: Double) -> Double {
        var v = x.truncatingRemainder(dividingBy: 360)
        if v > 180 { v -= 360 }
        if v < -180 { v += 360 }
        return v
    }

    /// Momento in cui la longitudine eclittica del Sole raggiunge `target` (0, 90, 180, 270) vicino a `guess`.
    static func solarMoment(target: Double, near guess: Date) -> Date {
        var lo = guess.addingTimeInterval(-5 * 86400)
        var hi = guess.addingTimeInterval(5 * 86400)
        for _ in 0..<40 {
            let mid = Date(timeIntervalSince1970: (lo.timeIntervalSince1970 + hi.timeIntervalSince1970) / 2)
            let l = Astrology.longitude(of: .sun, jd: Astro.julianDate(mid))
            if signedDifference(l - target) < 0 { lo = mid } else { hi = mid }
        }
        return lo
    }

    static func seasonMoments(year: Int) -> [(name: String, date: Date)] {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        func guess(_ m: Int, _ d: Int) -> Date {
            utc.date(from: DateComponents(year: year, month: m, day: d, hour: 12)) ?? Date()
        }
        return [
            ("Equinozio di primavera", solarMoment(target: 0, near: guess(3, 20))),
            ("Solstizio d'estate", solarMoment(target: 90, near: guess(6, 21))),
            ("Equinozio d'autunno", solarMoment(target: 180, near: guess(9, 23))),
            ("Solstizio d'inverno", solarMoment(target: 270, near: guess(12, 21)))
        ]
    }

    // MARK: Pasqua e feste mobili

    static func easter(year y: Int) -> (month: Int, day: Int) {
        let a = y % 19
        let b = y / 100
        let c = y % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1
        return (month, day)
    }

    static func julianDayNumber(year: Int, month: Int, day: Int) -> Int {
        let a = (14 - month) / 12
        let y = year + 4800 - a
        let m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    /// Data nel calendario giuliano (usato da diverse Chiese ortodosse).
    static func julianCalendar(jdn: Int) -> (year: Int, month: Int, day: Int) {
        let c = jdn + 32082
        let d = (4 * c + 3) / 1461
        let e = c - (1461 * d) / 4
        let m = (5 * e + 2) / 153
        let day = e - (153 * m + 2) / 5 + 1
        let month = m + 3 - 12 * (m / 10)
        let year = d - 4800 + m / 10
        return (year, month, day)
    }

    /// Feste e ricorrenze dell'anno, indicizzate per `mese*100 + giorno`.
    static func observances(year: Int, tz: TimeZone) -> [Int: [String]] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        var map: [Int: [String]] = [:]
        func add(_ m: Int, _ d: Int, _ text: String) {
            map[m * 100 + d, default: []].append(text)
        }
        func shifted(_ base: Date, _ days: Int) -> Date {
            cal.date(byAdding: .day, value: days, to: base) ?? base
        }
        func addDate(_ date: Date, _ text: String) {
            let c = cal.dateComponents([.month, .day], from: date)
            add(c.month ?? 1, c.day ?? 1, text)
        }

        // civili
        add(1, 1, "Capodanno (festa)")
        add(1, 6, "Epifania (festa)")
        add(4, 25, "Festa della Liberazione (festa)")
        add(5, 1, "Festa dei lavoratori (festa)")
        add(6, 2, "Festa della Repubblica (festa)")
        add(8, 15, "Ferragosto, Assunzione di Maria (festa)")
        add(11, 1, "Ognissanti (festa)")
        add(12, 8, "Immacolata Concezione (festa)")
        add(12, 25, "Natale (festa)")
        add(12, 26, "Santo Stefano (festa)")
        // giornate
        add(1, 27, "Giorno della Memoria")
        add(2, 10, "Giorno del Ricordo")
        add(3, 8, "Giornata internazionale della donna")
        add(3, 19, "Festa del papà")
        add(4, 22, "Giornata mondiale della Terra")
        add(5, 9, "Festa dell'Europa")
        add(6, 5, "Giornata mondiale dell'ambiente")
        add(10, 4, "San Francesco d'Assisi, patrono d'Italia")
        add(11, 4, "Giornata dell'Unità nazionale e delle Forze Armate")
        add(11, 20, "Giornata dei diritti dell'infanzia")
        add(11, 25, "Giornata contro la violenza sulle donne")
        add(12, 10, "Giornata dei diritti umani")
        add(12, 31, "San Silvestro, ultimo giorno dell'anno")

        // mobili legate alla Pasqua
        let e = easter(year: year)
        if let easterDate = cal.date(from: DateComponents(year: year, month: e.month, day: e.day, hour: 12)) {
            addDate(shifted(easterDate, -46), "Mercoledì delle Ceneri")
            addDate(shifted(easterDate, -7), "Domenica delle Palme")
            addDate(shifted(easterDate, -3), "Giovedì Santo")
            addDate(shifted(easterDate, -2), "Venerdì Santo")
            addDate(shifted(easterDate, -1), "Sabato Santo")
            addDate(easterDate, "Pasqua di Risurrezione (festa)")
            addDate(shifted(easterDate, 1), "Lunedì dell'Angelo (festa)")
            addDate(shifted(easterDate, 39), "Ascensione (giovedì; in Italia spesso la domenica seguente)")
            addDate(shifted(easterDate, 49), "Pentecoste")
            addDate(shifted(easterDate, 56), "Santissima Trinità")
            addDate(shifted(easterDate, 60), "Corpus Domini (giovedì; in Italia spesso la domenica seguente)")
            addDate(shifted(easterDate, 68), "Sacro Cuore di Gesù")
        }

        // domeniche particolari
        func sundays(_ month: Int, in range: ClosedRange<Int>) -> [Int] {
            var out: [Int] = []
            for d in range {
                if let dt = cal.date(from: DateComponents(year: year, month: month, day: d, hour: 12)),
                   cal.component(.weekday, from: dt) == 1 { out.append(d) }
            }
            return out
        }
        if let d = sundays(1, in: 7...13).first { add(1, d, "Battesimo del Signore") }
        if let d = sundays(5, in: 8...14).first { add(5, d, "Festa della mamma") }
        if let d = sundays(3, in: 25...31).last { add(3, d, "Inizia l'ora legale (lancette avanti di un'ora)") }
        if let d = sundays(10, in: 25...31).last { add(10, d, "Termina l'ora legale (lancette indietro di un'ora)") }
        // Avvento: la domenica tra 27 novembre e 3 dicembre
        var adventDay: Date?
        for d in 27...30 {
            if let dt = cal.date(from: DateComponents(year: year, month: 11, day: d, hour: 12)),
               cal.component(.weekday, from: dt) == 1 { adventDay = dt }
        }
        if adventDay == nil {
            for d in 1...3 {
                if let dt = cal.date(from: DateComponents(year: year, month: 12, day: d, hour: 12)),
                   cal.component(.weekday, from: dt) == 1 { adventDay = dt }
            }
        }
        if let a = adventDay {
            addDate(a, "Prima domenica d'Avvento")
            addDate(shifted(a, -7), "Cristo Re dell'Universo")
        }
        // Sacra Famiglia: domenica tra Natale e Capodanno, o il 30 dicembre
        let famiglia = sundays(12, in: 26...31).first
        add(12, famiglia ?? 30, "Sacra Famiglia di Gesù, Maria e Giuseppe")
        return map
    }
}

// MARK: - Eventi storici (Wikipedia)

struct AlmanacHistoryItem: Codable, Identifiable {
    let year: Int
    let text: String
    let kind: String      // "evento", "nato", "morto", "ricorrenza"
    var id: String { kind + String(year) + text }
}

enum AlmanacHistory {
    static let months = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno",
                         "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]

    /// Titolo della voce italiana di Wikipedia, per esempio «6 dicembre» o «1º gennaio».
    static func title(month: Int, day: Int) -> String {
        (day == 1 ? "1º" : String(day)) + " " + months[month - 1]
    }

    static func pageURL(month: Int, day: Int) -> URL? {
        let t = title(month: month, day: day).replacingOccurrences(of: " ", with: "_")
        guard let enc = t.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
        return URL(string: "https://it.wikipedia.org/wiki/" + enc)
    }

    static func parse(_ extract: String) -> [AlmanacHistoryItem] {
        var out: [AlmanacHistoryItem] = []
        var section = ""
        let pattern = "^(\\d{1,4})\\s*(a\\.\\s?C\\.)?\\s*[–—-]\\s*(.+)$"
        let regex = try? NSRegularExpression(pattern: pattern)
        for rawLine in extract.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("==") {
                if !line.hasPrefix("===") {
                    section = line.trimmingCharacters(in: CharacterSet(charactersIn: "= "))
                }
                continue
            }
            let kind: String
            switch section {
            case "Eventi": kind = "evento"
            case "Nati": kind = "nato"
            case "Morti": kind = "morto"
            case "Feste e ricorrenze": kind = "ricorrenza"
            default: continue
            }
            if kind == "ricorrenza" {
                if line.count > 3 && line.count < 220 { out.append(AlmanacHistoryItem(year: 0, text: line, kind: kind)) }
                continue
            }
            let ns = line as NSString
            guard let m = regex?.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges == 4 else { continue }
            var year = Int(ns.substring(with: m.range(at: 1))) ?? 0
            if m.range(at: 2).location != NSNotFound { year = -year }
            let text = ns.substring(with: m.range(at: 3))
            out.append(AlmanacHistoryItem(year: year, text: text, kind: kind))
        }
        return out
    }

    static func fetch(month: Int, day: Int) async throws -> [AlmanacHistoryItem] {
        var comps = URLComponents(string: "https://it.wikipedia.org/w/api.php")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "prop", value: "extracts"),
            URLQueryItem(name: "explaintext", value: "1"),
            URLQueryItem(name: "redirects", value: "1"),
            URLQueryItem(name: "titles", value: title(month: month, day: day)),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "formatversion", value: "2")
        ]
        guard let url = comps.url else { return [] }
        var req = URLRequest(url: url)
        req.setValue("GeoTrek/1.0 (app personale per iOS)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let query = root["query"] as? [String: Any],
              let pages = query["pages"] as? [[String: Any]],
              let extract = pages.first?["extract"] as? String else { return [] }
        return parse(extract)
    }
}

// MARK: - Vista

private struct UpcomingDay: Identifiable {
    let date: Date
    let text: String
    var id: String { text }
}

struct AlmanacView: View {
    @EnvironmentObject private var sensors: SensorManager

    @AppStorage("almUseGPS") private var useGPS = true
    @AppStorage("almLat") private var placeLat = 41.9
    @AppStorage("almLon") private var placeLon = 12.5
    @AppStorage("almTZ") private var placeTZ = "Europe/Rome"
    @AppStorage("almPlace") private var placeName = "Roma"

    @State private var picked = Date()
    @State private var sky: AlmanacSky?
    @State private var query = ""
    @State private var searching = false
    @State private var searchError: String?
    @State private var showPlace = false
    @State private var history: [AlmanacHistoryItem] = []
    @State private var historyKind = "evento"
    @State private var historyState = 0           // 0 caricamento, 1 ok, 2 errore
    @State private var showAllHistory = false

    // MARK: Luogo e giorno

    private var lat: Double { useGPS ? (sensors.location?.coordinate.latitude ?? placeLat) : placeLat }
    private var lon: Double { useGPS ? (sensors.location?.coordinate.longitude ?? placeLon) : placeLon }
    private var tz: TimeZone { useGPS ? TimeZone.current : (TimeZone(identifier: placeTZ) ?? TimeZone.current) }
    private var placeLabel: String {
        if useGPS { return sensors.location == nil ? "Posizione attuale (in attesa del GPS)" : "Posizione attuale" }
        return placeName
    }

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        c.locale = Locale(identifier: "it_IT")
        return c
    }

    private var dayStart: Date {
        let d = Calendar.current.dateComponents([.year, .month, .day], from: picked)
        let noon = cal.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: 12)) ?? picked
        return cal.startOfDay(for: noon)
    }
    private var dayEnd: Date { cal.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86400) }
    private var noonDate: Date { dayStart.addingTimeInterval(dayEnd.timeIntervalSince(dayStart) / 2) }
    private var comps: DateComponents { cal.dateComponents([.year, .month, .day, .weekday], from: dayStart) }
    private var month: Int { comps.month ?? 1 }
    private var dayOfMonth: Int { comps.day ?? 1 }
    private var year: Int { comps.year ?? 2000 }

    private var key: String {
        let la = Int((lat * 20).rounded())
        let lo = Int((lon * 20).rounded())
        return "\(la)|\(lo)|\(Int(dayStart.timeIntervalSince1970))|\(tz.identifier)"
    }

    private func fmt(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.timeZone = tz
        f.dateFormat = pattern
        return f
    }

    private func hm(_ d: Date?) -> String {
        guard let d else { return "–" }
        return fmt("HH:mm").string(from: d)
    }

    private func duration(_ s: TimeInterval) -> String {
        let total = Int(s.rounded())
        return "\(total / 3600) h \(String(format: "%02d", (total % 3600) / 60)) min"
    }

    // MARK: Corpo

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                headerCard
                placeCard
                saintCard
                if let s = sky { sunCard(s) } else { waitCard }
                if let s = sky { moonCard(s) }
                zodiacCard
                skyEventsCard
                AlmanacPersonalCard()
                AlmanacNotifyCard()
                observancesCard
                calendarsCard
                historyCard
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Almanacco")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: key) { await recompute() }
        .task(id: "\(month)-\(dayOfMonth)") { await loadHistory() }
    }

    private var waitCard: some View {
        Text("Calcolo di Sole e Luna…").foregroundStyle(.secondary).card()
    }

    @MainActor
    private func recompute() async {
        let start = dayStart
        let end = dayEnd
        let prev = cal.date(byAdding: .day, value: -1, to: start) ?? start.addingTimeInterval(-86400)
        let la = lat
        let lo = lon
        let result = await Task.detached(priority: .userInitiated) {
            AlmanacCalc.compute(start: start, end: end, previousStart: prev, lat: la, lon: lo)
        }.value
        sky = result
    }

    // MARK: Intestazione

    private var headerCard: some View {
        let ordinal = cal.ordinality(of: .day, in: .year, for: dayStart) ?? 1
        let total = cal.range(of: .day, in: .year, for: dayStart)?.count ?? 365
        let iso = Calendar(identifier: .iso8601)
        let week = iso.component(.weekOfYear, from: noonDate)
        let leapText = total == 366 ? "anno bisestile" : "anno non bisestile"
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                VStack(spacing: 2) {
                    Text(fmt("EEEE").string(from: dayStart).capitalized)
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.brass)
                    Text(fmt("d MMMM yyyy").string(from: dayStart))
                        .font(.title2.weight(.semibold))
                }
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
            }
            HStack {
                DatePicker("Giorno", selection: $picked, displayedComponents: .date)
                    .labelsHidden()
                Spacer()
                Button("Oggi") { picked = Date() }.buttonStyle(.bordered)
            }
            ProgressView(value: Double(ordinal), total: Double(total)).tint(Theme.brass)
            HStack {
                stat("Giorno dell'anno", "\(ordinal) / \(total)")
                Spacer()
                stat("Alla fine dell'anno", "\(total - ordinal) giorni")
                Spacer()
                stat("Settimana", "\(week)")
            }
            Text("Anno trascorso: \(Geo.number(Double(ordinal) / Double(total) * 100, 1))% · \(leapText)")
                .font(.caption).foregroundStyle(.secondary)
        }
        .card()
    }

    private func shift(_ days: Int) {
        picked = Calendar.current.date(byAdding: .day, value: days, to: picked) ?? picked
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
    }

    // MARK: Luogo

    private var placeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation { showPlace.toggle() }
            } label: {
                HStack {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(Theme.brass)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Luogo per alba, tramonto e Luna").font(.caption).foregroundStyle(.secondary)
                        Text(placeLabel).font(.subheadline.weight(.semibold))
                    }
                    Spacer()
                    Image(systemName: showPlace ? "chevron.up" : "chevron.down").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            if showPlace {
                Toggle("Usa la posizione GPS", isOn: $useGPS)
                if !useGPS {
                    HStack {
                        TextField("Città (es. Torino, Tokyo)", text: $query)
                            .textFieldStyle(.roundedBorder)
                            .submitLabel(.search)
                            .onSubmit { Task { await searchPlace() } }
                        Button {
                            Task { await searchPlace() }
                        } label: {
                            if searching { ProgressView() } else { Image(systemName: "magnifyingglass") }
                        }
                        .buttonStyle(.bordered)
                    }
                    if let e = searchError { Text(e).font(.caption).foregroundStyle(Theme.signal) }
                    Text("\(Geo.number(abs(placeLat), 3))° \(placeLat >= 0 ? "N" : "S"), \(Geo.number(abs(placeLon), 3))° \(placeLon >= 0 ? "E" : "O") · fuso \(placeTZ)")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }

    @MainActor
    private func searchPlace() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        searching = true
        searchError = nil
        defer { searching = false }
        do {
            let marks = try await CLGeocoder().geocodeAddressString(text)
            guard let m = marks.first, let loc = m.location else {
                searchError = "Luogo non trovato."
                return
            }
            let main = m.locality ?? m.name ?? text
            let region = [m.administrativeArea, m.country].compactMap { $0 }.joined(separator: ", ")
            placeName = region.isEmpty ? main : main + ", " + region
            placeLat = loc.coordinate.latitude
            placeLon = loc.coordinate.longitude
            placeTZ = m.timeZone?.identifier ?? TimeZone.current.identifier
        } catch {
            searchError = "Ricerca non riuscita. Serve una connessione a Internet."
        }
    }

    // MARK: Santo del giorno

    private var saintCard: some View {
        let s = SaintsCalendar.day(month: month, day: dayOfMonth)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Santo del giorno").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if let s {
                Text(SaintDay.title(s.main)).font(.title3.weight(.semibold))
                if let g = s.grado {
                    Text(g).font(.caption.weight(.semibold)).foregroundStyle(Theme.brass)
                }
                if let n = SaintDay.note(s.main) {
                    Text(String(n.prefix(1)).uppercased() + String(n.dropFirst())).font(.subheadline).foregroundStyle(.secondary)
                }
                if !s.others.isEmpty {
                    Divider().overlay(Color.white.opacity(0.08))
                    Text("Si ricordano anche").font(.caption).foregroundStyle(.secondary)
                    ForEach(s.others, id: \.self) { o in
                        HStack(alignment: .firstTextBaseline) {
                            Text("•")
                            Text(SaintDay.title(o)) + Text(SaintDay.note(o).map { ", " + $0 } ?? "").foregroundColor(.secondary)
                        }
                        .font(.subheadline)
                    }
                }
                if let v = s.vetus {
                    Text("Forma straordinaria: \(SaintDay.title(v))").font(.caption).foregroundStyle(.secondary)
                }
                if !s.martyrology.isEmpty {
                    DisclosureGroup("Martirologio Romano (\(s.martyrology.count))") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(s.martyrology, id: \.self) { m in
                                HStack(alignment: .firstTextBaseline) { Text("•"); Text(m) }.font(.subheadline)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    }
                    .font(.subheadline)
                    .tint(Theme.brass)
                }
                let lives = SaintsCalendar.lives(month: month, day: dayOfMonth)
                ForEach(lives) { life in
                    DisclosureGroup("Vita: \(life.nome)") {
                        VStack(alignment: .leading, spacing: 6) {
                            if let t = life.titolo { Text([t, life.epoca].compactMap { $0 }.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary) }
                            if let p = life.patronati, !p.isEmpty { Text("Patrono: \(p)").font(.caption) }
                            if let sy = life.simboli, !sy.isEmpty { Text("Simboli: \(sy)").font(.caption) }
                            if let v = life.vita { Text(v).font(.subheadline) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    }
                    .font(.subheadline)
                    .tint(Theme.brass)
                }
                let names = s.names
                if !names.isEmpty {
                    Divider().overlay(Color.white.opacity(0.08))
                    Text("Onomastici").font(.caption).foregroundStyle(.secondary)
                    Text(names.joined(separator: " · ")).font(.subheadline)
                }
            } else {
                Text("Nessun dato per questa data.").foregroundStyle(.secondary)
            }
            NavigationLink {
                NameDaySearchView()
            } label: {
                Label("Cerca l'onomastico di un nome", systemImage: "magnifyingglass")
                    .font(.subheadline)
            }
            Text("Santi, Martirologio Romano, vite e onomastici dal calendario dell'app Devotio.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    // MARK: Sole

    private func sunCard(_ s: AlmanacSky) -> some View {
        let diff = s.dayLength - s.previousDayLength
        let diffText: String = {
            if s.alwaysUp || s.alwaysDown { return "" }
            let sec = Int(diff.rounded())
            let sign = sec >= 0 ? "+" : "−"
            return "\(sign)\(abs(sec) / 60) min \(String(format: "%02d", abs(sec) % 60)) s rispetto a ieri"
        }()
        return VStack(alignment: .leading, spacing: 12) {
            Text("Sole").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if s.alwaysUp {
                Text("Il Sole non tramonta: giorno polare.").font(.subheadline)
            } else if s.alwaysDown {
                Text("Il Sole non sorge: notte polare.").font(.subheadline)
            }
            HStack {
                bigTime("Alba", s.sunrise, "sunrise.fill")
                Spacer()
                bigTime("Mezzogiorno solare", s.noon, "sun.max.fill")
                Spacer()
                bigTime("Tramonto", s.sunset, "sunset.fill")
            }
            Divider().overlay(Color.white.opacity(0.08))
            row("Durata del giorno", duration(s.dayLength))
            row("Durata della notte", duration(s.nightLength))
            if !diffText.isEmpty { Text(diffText).font(.caption).foregroundStyle(.secondary) }
            row("Crepuscolo civile", "\(hm(s.dawn)) – \(hm(s.dusk))")
            row("Altezza massima del Sole", "\(Geo.number(s.maxAltitude, 1))°")
            Text("Luogo: \(placeLabel). Orari nel fuso \(tz.identifier).")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    private func bigTime(_ label: String, _ date: Date?, _ symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(Theme.brass)
            Text(hm(date)).font(.title3.weight(.semibold)).monospacedDigit()
            Text(label).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline).monospacedDigit().multilineTextAlignment(.trailing)
        }
    }

    // MARK: Luna

    private func moonCard(_ s: AlmanacSky) -> some View {
        let st = MoonMath.state(noonDate)
        let jd = Astro.julianDate(noonDate)
        let moonSign = Zodiac.sign(of: Astrology.longitude(of: .moon, jd: jd))
        return VStack(alignment: .leading, spacing: 10) {
            Text("Luna").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 14) {
                Image(systemName: "moonphase.waxing.gibbous").font(.system(size: 34)).foregroundStyle(Theme.brass)
                VStack(alignment: .leading, spacing: 2) {
                    Text(st.name).font(.title3.weight(.semibold))
                    Text("Illuminata al \(Geo.number(st.illumination * 100))% · età \(Geo.number(st.ageDays, 1)) giorni")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            row("Sorge", hm(s.moonrise))
            row("Tramonta", hm(s.moonset))
            row("Distanza", "\(Geo.number(st.distanceKm)) km")
            row("Luna nel segno", "\(moonSign.glyph) \(moonSign.name)")
            Text(st.waxing
                 ? "Luna crescente («gobba a ponente, luna crescente»). Nella tradizione contadina, senza riscontri scientifici, si associa alla semina di piante da foglia e da fiore."
                 : "Luna calante («gobba a levante, luna calante»). Nella tradizione contadina, senza riscontri scientifici, si associa a radici, potature e travasi.")
                .font(.caption2).foregroundStyle(.secondary)
            NavigationLink {
                MoonHubView()
            } label: {
                Label("Apri lo strumento Luna", systemImage: "moon.stars").font(.subheadline)
            }
        }
        .card()
    }

    // MARK: Segni

    private static let signRanges = ["21 mar – 19 apr", "20 apr – 20 mag", "21 mag – 20 giu", "21 giu – 22 lug",
                                     "23 lug – 22 ago", "23 ago – 22 set", "23 set – 22 ott", "23 ott – 21 nov",
                                     "22 nov – 21 dic", "22 dic – 19 gen", "20 gen – 18 feb", "19 feb – 20 mar"]
    private static let birthstones = ["Granato", "Ametista", "Acquamarina", "Diamante", "Smeraldo", "Perla",
                                      "Rubino", "Peridoto", "Zaffiro", "Opale", "Topazio", "Turchese"]
    private static let birthFlowers = ["Garofano", "Viola", "Narciso", "Margherita", "Mughetto", "Rosa",
                                       "Speronella", "Gladiolo", "Astro", "Calendula", "Crisantemo", "Agrifoglio"]

    private var zodiacCard: some View {
        let jd = Astro.julianDate(noonDate)
        let lon = Astrology.longitude(of: .sun, jd: jd)
        let sign = Zodiac.sign(of: lon)
        let into = Zodiac.degreeInSign(lon)
        let daysLeft = Int(((30 - into) / 0.9856).rounded(.up))
        let next = Zodiac.signs[(sign.index + 1) % 12]
        let ch = ChineseAstrology.reading(for: noonDate, in: tz)
        let element = ChineseAstrology.elements[ch.yearStem / 2]
        return VStack(alignment: .leading, spacing: 10) {
            Text("Segni e oroscopo").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 14) {
                Text(sign.glyph).font(.system(size: 44))
                VStack(alignment: .leading, spacing: 2) {
                    Text(sign.name).font(.title3.weight(.semibold))
                    Text("Segno zodiacale (zodiaco tropicale) · \(AlmanacView.signRanges[sign.index])")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            row("Elemento · modalità", "\(sign.element) · \(sign.modality)")
            row("Pianeta dominante", sign.ruler)
            row("Posizione del Sole", Zodiac.format(lon))
            row("Prossimo segno", "\(next.name) tra circa \(daysLeft) giorni")
            Divider().overlay(Color.white.opacity(0.08))
            HStack(spacing: 12) {
                Text(ChineseAstrology.animalEmoji[ch.animal]).font(.system(size: 36))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Anno cinese: \(ChineseAstrology.animals[ch.animal]) di \(element)").font(.subheadline.weight(.semibold))
                    Text("Data lunare: giorno \(ch.lunarDay) del mese \(ch.lunarMonth)\(ch.leapMonth ? " (bisestile)" : "")")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider().overlay(Color.white.opacity(0.08))
            row("Pietra del mese", AlmanacView.birthstones[month - 1])
            row("Fiore del mese", AlmanacView.birthFlowers[month - 1])
            Text("Astrologia e simboli di nascita sono tradizione culturale, senza riscontro scientifico. Per tema natale e oroscopo cinese completo c'è lo strumento Astrologia.")
                .font(.caption2).foregroundStyle(.secondary)
            NavigationLink {
                AstrologyView()
            } label: {
                Label("Apri Astrologia", systemImage: "circle.grid.cross").font(.subheadline)
            }
        }
        .card()
    }

    // MARK: Eventi del cielo

    private var skyEventsCard: some View {
        let moments = AlmanacCalc.seasonMoments(year: year)
        let phases = MoonMath.upcoming(from: dayStart, count: 5)
        let todayPhases = phases.filter { $0.date >= dayStart && $0.date < dayEnd }
        let nextSeason = moments.first(where: { $0.date >= dayStart })
            ?? AlmanacCalc.seasonMoments(year: year + 1).first
        let todaySeason = moments.first(where: { $0.date >= dayStart && $0.date < dayEnd })
        return VStack(alignment: .leading, spacing: 10) {
            Text("Eventi del cielo").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if let t = todaySeason {
                Label("\(t.name) alle \(hm(t.date))", systemImage: "sun.max.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brass)
            }
            ForEach(todayPhases) { p in
                Label("\(p.name) alle \(hm(p.date))", systemImage: "moon.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brass)
            }
            if let n = nextSeason {
                row("Prossima stagione", "\(n.name), \(fmt("d MMM, HH:mm").string(from: n.date))")
            }
            if let sh = MeteorShowers.all.map({ ($0, $0.nextPeak(after: dayStart)) }).min(by: { $0.1 < $1.1 }) {
                row("Prossimo sciame", "\(sh.0.name), \(fmt("d MMM").string(from: sh.1))")
            }
            if let ec = EclipseFinder.upcoming(from: dayStart, years: 3, lat: lat, lon: lon).first {
                row("Prossima eclissi", "\(ec.title), \(fmt("d MMM yyyy").string(from: ec.date))")
            }
            NavigationLink {
                SkyEventsHubView(start: 1)
            } label: {
                Label("Eclissi, congiunzioni, meteore e ISS", systemImage: "calendar.badge.clock").font(.subheadline)
            }
            Text("Prossime fasi lunari").font(.caption).foregroundStyle(.secondary)
            ForEach(phases) { p in
                row(p.name, fmt("EEE d MMM, HH:mm").string(from: p.date))
            }
            Text("Orari calcolati, precisi a pochi minuti.").font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    // MARK: Feste

    private var observancesCard: some View {
        let map = AlmanacCalc.observances(year: year, tz: tz)
        let today = map[month * 100 + dayOfMonth] ?? []
        // prossime ricorrenze
        var upcoming: [UpcomingDay] = []
        for (k, list) in map {
            let m = k / 100
            let d = k % 100
            guard let dt = cal.date(from: DateComponents(year: year, month: m, day: d, hour: 12)), dt > dayStart else { continue }
            for text in list where text.contains("(festa)") || text.contains("Pasqua") || text.contains("Pentecoste") || text.contains("Avvento") {
                upcoming.append(UpcomingDay(date: dt, text: text))
            }
        }
        upcoming.sort { $0.date < $1.date }
        let nextOnes = Array(upcoming.prefix(4))
        return VStack(alignment: .leading, spacing: 10) {
            Text("Feste e ricorrenze").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if today.isEmpty {
                Text("Nessuna festa civile o liturgica particolare in questa data.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(today, id: \.self) { t in
                    Label(t, systemImage: "star.fill").font(.subheadline)
                }
            }
            if !nextOnes.isEmpty {
                Divider().overlay(Color.white.opacity(0.08))
                Text("Prossime").font(.caption).foregroundStyle(.secondary)
                ForEach(nextOnes) { item in
                    let days = cal.dateComponents([.day], from: dayStart, to: cal.startOfDay(for: item.date)).day ?? 0
                    row(item.text.replacingOccurrences(of: " (festa)", with: ""),
                        "\(fmt("d MMM").string(from: item.date)) · tra \(days) g")
                }
            }
        }
        .card()
    }

    // MARK: Altri calendari

    private func calendarText(_ id: Calendar.Identifier) -> String {
        var c = Calendar(identifier: id)
        c.timeZone = tz
        let df = DateFormatter()
        df.calendar = c
        df.timeZone = tz
        df.locale = Locale(identifier: "it_IT")
        df.dateStyle = .long
        return df.string(from: noonDate)
    }

    private var calendarsCard: some View {
        let jdn = AlmanacCalc.julianDayNumber(year: year, month: month, day: dayOfMonth)
        let j = AlmanacCalc.julianCalendar(jdn: jdn)
        let julianText = "\(j.day) \(AlmanacHistory.months[max(0, min(11, j.month - 1))]) \(j.year)"
        return VStack(alignment: .leading, spacing: 8) {
            Text("Altri calendari").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            row("Giuliano (ortodosso)", julianText)
            row("Ebraico", calendarText(.hebrew))
            row("Islamico", calendarText(.islamicUmmAlQura))
            row("Persiano", calendarText(.persian))
            row("Copto", calendarText(.coptic))
            row("Buddista", calendarText(.buddhist))
            row("Giapponese", calendarText(.japanese))
            Divider().overlay(Color.white.opacity(0.08))
            row("Giorno giuliano (JDN)", "\(jdn)")
            row("Giorno giuliano modificato", "\(jdn - 2400001)")
            Text("I giorni nei calendari ebraico e islamico iniziano al tramonto del giorno precedente.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    // MARK: Accadde oggi

    private var shownHistory: [AlmanacHistoryItem] {
        let items = history.filter { $0.kind == historyKind }
        if historyKind == "ricorrenza" { return items }
        return items.sorted { $0.year < $1.year }
    }

    private var historyCard: some View {
        let items = shownHistory
        let limit = showAllHistory ? items.count : 12
        return VStack(alignment: .leading, spacing: 10) {
            Text("Accadde oggi").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Picker("Tipo", selection: $historyKind) {
                Text("Eventi").tag("evento")
                Text("Nati").tag("nato")
                Text("Morti").tag("morto")
                Text("Ricorrenze").tag("ricorrenza")
            }
            .pickerStyle(.segmented)
            if historyState == 0 {
                HStack { ProgressView(); Text("Caricamento da Wikipedia…").font(.caption).foregroundStyle(.secondary) }
            } else if historyState == 2 {
                Text("Impossibile caricare: serve una connessione a Internet (i dati già visti restano salvati).")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Riprova") { Task { await loadHistory() } }
            } else if items.isEmpty {
                Text("Nessuna voce trovata.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(Array(items.prefix(limit))) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        if item.kind != "ricorrenza" {
                            Text(item.year < 0 ? "\(-item.year) a.C." : String(item.year))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brass)
                                .frame(width: 62, alignment: .trailing).monospacedDigit()
                        }
                        Text(item.text).font(.subheadline)
                    }
                }
                if items.count > 12 {
                    Button(showAllHistory ? "Mostra meno" : "Mostra tutti (\(items.count))") {
                        showAllHistory.toggle()
                    }
                }
            }
            if let url = AlmanacHistory.pageURL(month: month, day: dayOfMonth) {
                Link("Apri la pagina completa su Wikipedia", destination: url).font(.caption)
            }
            Text("Fonte: Wikipedia in italiano, licenza CC BY-SA 4.0.").font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    @MainActor
    private func loadHistory() async {
        let m = month
        let d = dayOfMonth
        let cacheKey = "almHist-\(m)-\(d)"
        showAllHistory = false
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let cached = try? JSONDecoder().decode([AlmanacHistoryItem].self, from: data), !cached.isEmpty {
            history = cached
            historyState = 1
            return
        }
        historyState = 0
        history = []
        do {
            let items = try await AlmanacHistory.fetch(month: m, day: d)
            if m == month && d == dayOfMonth {
                history = items
                historyState = items.isEmpty ? 2 : 1
            }
            if !items.isEmpty, let data = try? JSONEncoder().encode(items) {
                UserDefaults.standard.set(data, forKey: cacheKey)
            }
        } catch {
            historyState = 2
        }
    }
}

// MARK: - Ricerca onomastici

struct NameDaySearchView: View {
    @State private var query = ""

    private static let months = AlmanacHistory.months

    var body: some View {
        List {
            Section {
                TextField("Nome (es. Giuseppe, Chiara)", text: $query)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
            }
            let results = SaintsCalendar.search(query)
            if query.count >= 2 && results.isEmpty {
                Text("Nessun santo trovato con questo nome.").foregroundStyle(.secondary)
            }
            ForEach(Array(results.enumerated()), id: \.offset) { _, r in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(r.0.day) \(NameDaySearchView.months[r.0.month - 1])")
                        .font(.headline)
                    Text(r.1).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Onomastici")
        .navigationBarTitleDisplayMode(.inline)
    }
}
