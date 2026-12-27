import SwiftUI
import CoreLocation

struct AstrologyView: View {
    @EnvironmentObject private var sensors: SensorManager

    @AppStorage("astroBirth") private var birthStamp: Double = 0
    @AppStorage("astroLat") private var lat: Double = 41.9
    @AppStorage("astroLon") private var lon: Double = 12.5
    @AppStorage("astroTZ") private var tzID: String = "Europe/Rome"
    @AppStorage("astroPlace") private var place: String = ""
    @AppStorage("astroHouse") private var houseRaw: Int = 0
    @State private var mode = 0                 // 0 tema di nascita, 1 cielo di adesso
    @State private var query = ""
    @State private var searching = false
    @State private var error: String?
    @State private var chart: NatalChart?
    @State private var candidates: [PlaceCandidate] = []
    @State private var justConfirmed = false
    @State private var tzNote: String?

    private var tz: TimeZone { TimeZone(identifier: tzID) ?? .current }
    private var system: HouseSystem { HouseSystem(rawValue: houseRaw) ?? .placidus }

    private var birthDate: Binding<Date> {
        Binding(get: { birthStamp == 0 ? Date() : Date(timeIntervalSince1970: birthStamp) },
                set: { birthStamp = $0.timeIntervalSince1970 })
    }

    private var chartKey: String {
        "\(mode)-\(Int(birthStamp))-\(lat)-\(lon)-\(houseRaw)-\(sensors.location?.coordinate.latitude ?? 0)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Picker("Cosa calcolare", selection: $mode) {
                    Text("Tema di nascita").tag(0)
                    Text("Cielo di adesso").tag(1)
                    Text("Cinese").tag(2)
                }
                .pickerStyle(.segmented)

                if mode == 1 { nowCard } else { inputCard }

                if mode == 2 {
                    ChineseHoroscopeCards(date: birthDate.wrappedValue, tz: tz)
                } else if let chart {
                    summaryCard(chart)
                    wheelCard(chart)
                    planetsCard(chart)
                    housesCard(chart)
                    aspectsCard(chart)
                }

                if mode != 2 {
                Text("I calcoli sono astronomici: posizioni apparenti dei corpi sull'eclittica (zodiaco tropicale) viste dal luogo e dall'istante scelti. L'interpretazione astrologica non ha riscontro scientifico: qui è mostrata solo come tradizione culturale.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Astrologia")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: chartKey) { recompute() }
        .onAppear {
            if birthStamp == 0 { birthStamp = Date().timeIntervalSince1970 }
        }
    }

    // MARK: Calcolo

    private func recompute() {
        if mode == 1 {
            let la = sensors.location?.coordinate.latitude ?? lat
            let lo = sensors.location?.coordinate.longitude ?? lon
            chart = Astrology.chart(date: Date(), lat: la, lon: lo, system: system)
        } else if birthStamp != 0 {
            chart = Astrology.chart(date: Date(timeIntervalSince1970: birthStamp), lat: lat, lon: lon, system: system)
        }
    }

    // MARK: Dati di nascita

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dati di nascita").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            DatePicker("Data e ora locali", selection: birthDate)
                .environment(\.timeZone, tz)
            HStack {
                TextField("Città di nascita (es. Napoli)", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await search() } }
                Button { Task { await search() } } label: {
                    if searching { ProgressView() } else { Text("Cerca") }
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.brass)
                .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || searching)
            }
            Button {
                if let l = sensors.location {
                    applyPlace(PlaceCandidate(name: "La mia posizione", detail: "Preso dal GPS",
                                              lat: l.coordinate.latitude, lon: l.coordinate.longitude,
                                              tzID: TimeZone.current.identifier))
                    candidates = []
                    error = nil
                } else {
                    error = "La posizione GPS non è ancora disponibile."
                }
            } label: {
                Label("Usa la mia posizione", systemImage: "location")
            }
            .font(.footnote)
            .tint(Theme.brass)

            placeStatus

            if candidates.count > 1 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ho trovato più luoghi: tocca quello giusto").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(candidates) { c in
                        Button {
                            applyPlace(c)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(c.name).font(.subheadline.weight(.medium))
                                    Text(c.detail).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if abs(c.lat - lat) < 0.0001 && abs(c.lon - lon) < 0.0001 {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                }
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if let e = error { Label(e, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Theme.signal) }

            Picker("Sistema delle case", selection: $houseRaw) {
                ForEach(HouseSystem.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .font(.subheadline)

            Text("L'ora di nascita conta: l'ascendente cambia di circa un segno ogni due ore. Il fuso orario, compresa l'ora legale storica, è quello del luogo scelto; se cambi luogo l'ora scritta sull'orologio resta la stessa.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    /// Riquadro che dice chiaramente quale luogo è in uso.
    private var placeStatus: some View {
        let date = birthDate.wrappedValue
        let offset = tz.secondsFromGMT(for: date)
        let dst = tz.isDaylightSavingTime(for: date)
        let sign = offset >= 0 ? "+" : "−"
        let h = abs(offset) / 3600
        let m = (abs(offset) % 3600) / 60
        let utc = "UTC\(sign)\(h)" + (m == 0 ? "" : String(format: ":%02d", m))
        var fmt = Date.FormatStyle(date: .omitted, time: .shortened)
        fmt.timeZone = tz
        var fmtUTC = Date.FormatStyle(date: .omitted, time: .shortened)
        fmtUTC.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return Group {
            if place.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "questionmark.circle.fill").foregroundStyle(.orange).font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Luogo non ancora scelto").font(.subheadline.weight(.semibold))
                        Text("Scrivi la città e premi «Cerca». Finché non c'è un luogo uso Roma come esempio.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.12)))
            } else {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.title3)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(justConfirmed ? "Luogo riconosciuto e impostato" : "Luogo in uso")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                        Text(place).font(.headline)
                        Text("\(Geo.number(abs(lat), 3))° \(lat >= 0 ? "N" : "S"), \(Geo.number(abs(lon), 3))° \(lon >= 0 ? "E" : "O")")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text("Fuso \(tzID) · \(utc)\(dst ? " (ora legale)" : "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Ora locale \(date.formatted(fmt)) = \(date.formatted(fmtUTC)) UTC")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        if let tzNote { Text(tzNote).font(.caption2).foregroundStyle(.orange) }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.green.opacity(justConfirmed ? 0.18 : 0.10)))
                .animation(.easeOut(duration: 0.3), value: justConfirmed)
            }
        }
    }

    private var nowCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Il cielo in questo momento").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(Date().formatted(date: .complete, time: .shortened)).font(.subheadline)
            Text(sensors.location == nil ? "GPS non disponibile: uso l'ultimo luogo impostato." : "Dal tuo luogo, preso dal GPS.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker("Sistema delle case", selection: $houseRaw) {
                ForEach(HouseSystem.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .font(.subheadline)
        }
        .card()
    }

    @MainActor
    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        searching = true
        error = nil
        justConfirmed = false
        candidates = []
        defer { searching = false }
        do {
            let marks = try await CLGeocoder().geocodeAddressString(text)
            var found: [PlaceCandidate] = []
            for m in marks {
                guard let loc = m.location else { continue }
                let main = m.locality ?? m.name ?? text
                let region = [m.administrativeArea, m.country].compactMap { $0 }.joined(separator: ", ")
                let name = region.isEmpty ? main : main + ", " + region
                let detail = "\(Geo.number(abs(loc.coordinate.latitude), 2))° \(loc.coordinate.latitude >= 0 ? "N" : "S"), \(Geo.number(abs(loc.coordinate.longitude), 2))° \(loc.coordinate.longitude >= 0 ? "E" : "O")"
                let cand = PlaceCandidate(name: name, detail: detail, lat: loc.coordinate.latitude,
                                          lon: loc.coordinate.longitude, tzID: m.timeZone?.identifier)
                if !found.contains(where: { abs($0.lat - cand.lat) < 0.05 && abs($0.lon - cand.lon) < 0.05 }) {
                    found.append(cand)
                }
                if found.count == 5 { break }
            }
            guard let first = found.first else {
                error = "Non ho trovato «\(text)». Controlla l'ortografia o aggiungi la nazione (es. «Portland, Stati Uniti»)."
                return
            }
            candidates = found
            applyPlace(first)
            if found.count == 1 { candidates = [] }
        } catch {
            self.error = "Ricerca non riuscita: serve una connessione a Internet. Puoi usare «La mia posizione»."
        }
    }

    /// Imposta il luogo e il fuso, lasciando invariata l'ora scritta sull'orologio.
    private func applyPlace(_ c: PlaceCandidate) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let wall = cal.dateComponents([.year, .month, .day, .hour, .minute], from: birthDate.wrappedValue)
        lat = c.lat
        lon = c.lon
        place = c.name
        query = c.name
        tzNote = nil
        if let id = c.tzID, TimeZone(identifier: id) != nil {
            tzID = id
        } else {
            tzNote = "Il fuso orario non è stato fornito: uso \(tzID). Verifica che sia corretto."
        }
        var cal2 = Calendar(identifier: .gregorian)
        cal2.timeZone = TimeZone(identifier: tzID) ?? .current
        if let d = cal2.date(from: wall) { birthStamp = d.timeIntervalSince1970 }
        justConfirmed = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // MARK: Risultati

    private func summaryCard(_ c: NatalChart) -> some View {
        let sun = c.point(.sun)!
        let moon = c.point(.moon)!
        return VStack(alignment: .leading, spacing: 12) {
            Text("I tre punti principali").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            big("☉", "Sole", sun.longitude)
            big("☽", "Luna", moon.longitude)
            big("AC", "Ascendente", c.ascendant)
            big("MC", "Medio Cielo", c.midheaven)
            if c.fellBack {
                Text("A questa latitudine le case di Placidus non si possono calcolare: ho usato il metodo di Porfirio.")
                    .font(.caption)
                    .foregroundStyle(Theme.signal)
            }
        }
        .card()
    }

    private func big(_ glyph: String, _ title: String, _ lon: Double) -> some View {
        let s = Zodiac.sign(of: lon)
        return HStack(spacing: 12) {
            Text(glyph).font(.system(size: 26)).frame(width: 40).foregroundStyle(Theme.brass)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text("\(s.glyph) \(Zodiac.format(lon))").font(.headline)
                Text("\(s.element) · \(s.modality) · governato da \(s.ruler)").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private func wheelCard(_ c: NatalChart) -> some View {
        VStack(spacing: 8) {
            ChartWheel(chart: c)
                .aspectRatio(1, contentMode: .fit)
            Text("L'ascendente è a sinistra, il Medio Cielo in alto; i segni procedono in senso antiorario.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func planetsCard(_ c: NatalChart) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pianeti nei segni e nelle case").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(c.points) { p in
                HStack(alignment: .firstTextBaseline) {
                    Text(p.body.glyph).font(.title3).frame(width: 30).foregroundStyle(Theme.brass)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.body.name + (p.retrograde && p.body != .node ? "  ℞ retrogrado" : ""))
                            .font(.subheadline.weight(.medium))
                        Text("\(Zodiac.sign(of: p.longitude).glyph) \(Zodiac.format(p.longitude))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("casa \(p.house)").font(.subheadline.monospacedDigit())
                }
                Divider().overlay(Color.white.opacity(0.08))
            }
        }
        .card()
    }

    private func housesCard(_ c: NatalChart) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Le dodici case (\(c.system.title))").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(0..<12, id: \.self) { i in
                HStack(alignment: .firstTextBaseline) {
                    Text("\(i + 1)").font(.headline.monospacedDigit()).frame(width: 26).foregroundStyle(Theme.brass)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Zodiac.sign(of: c.cusps[i]).glyph) \(Zodiac.format(c.cusps[i]))").font(.subheadline)
                        Text(Astrology.houseThemes[i]).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    let inside = c.points.filter { $0.house == i + 1 }.map { $0.body.glyph }.joined(separator: " ")
                    if !inside.isEmpty { Text(inside).font(.subheadline) }
                }
                Divider().overlay(Color.white.opacity(0.08))
            }
        }
        .card()
    }

    private func aspectsCard(_ c: NatalChart) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aspetti principali").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if c.aspects.isEmpty {
                Text("Nessun aspetto entro gli orbi usati.").font(.subheadline)
            }
            ForEach(c.aspects) { a in
                HStack {
                    Text("\(a.a.glyph) \(a.a.name)").font(.subheadline)
                    Spacer()
                    Text(a.name).font(.subheadline).foregroundStyle(Theme.brass)
                    Spacer()
                    Text("\(a.b.glyph) \(a.b.name)").font(.subheadline)
                }
                Text("scarto \(Geo.number(a.orb, 1))°").font(.caption2).foregroundStyle(.secondary)
                Divider().overlay(Color.white.opacity(0.08))
            }
            Text("Orbi: congiunzione e opposizione 8°, trigono e quadrato 6°, sestile 4°.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }
}

// MARK: - Ruota del tema

struct ChartWheel: View {
    let chart: NatalChart

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2 - 4
            let signInner = outer * 0.84
            let planetR = outer * 0.66
            let houseInner = outer * 0.36
            let asc = chart.ascendant

            func angle(_ lon: Double) -> Double { (180 + (lon - asc)) * .pi / 180 }
            func pt(_ lon: Double, _ r: CGFloat) -> CGPoint {
                let a = angle(lon)
                return CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y - r * CGFloat(sin(a)))
            }

            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - outer, y: c.y - outer, width: outer * 2, height: outer * 2)),
                       with: .color(Theme.brass.opacity(0.8)), lineWidth: 1.4)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - signInner, y: c.y - signInner, width: signInner * 2, height: signInner * 2)),
                       with: .color(Theme.brass.opacity(0.5)), lineWidth: 0.8)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - houseInner, y: c.y - houseInner, width: houseInner * 2, height: houseInner * 2)),
                       with: .color(.white.opacity(0.25)), lineWidth: 0.8)

            // segni
            for s in Zodiac.signs {
                let start = Double(s.index) * 30
                var line = Path()
                line.move(to: pt(start, signInner))
                line.addLine(to: pt(start, outer))
                ctx.stroke(line, with: .color(Theme.brass.opacity(0.5)), lineWidth: 0.8)
                let mid = pt(start + 15, (outer + signInner) / 2)
                ctx.draw(Text(s.glyph).font(.system(size: outer * 0.075)).foregroundColor(Theme.brass), at: mid)
            }

            // case
            for i in 0..<12 {
                let cusp = chart.cusps[i]
                let main = (i % 3 == 0)
                var line = Path()
                line.move(to: pt(cusp, houseInner))
                line.addLine(to: pt(cusp, signInner))
                ctx.stroke(line, with: .color(.white.opacity(main ? 0.65 : 0.25)), lineWidth: main ? 1.4 : 0.7)
                let next = chart.cusps[(i + 1) % 12]
                let mid = cusp + Geo.normalized(next - cusp) / 2
                ctx.draw(Text("\(i + 1)").font(.system(size: outer * 0.055)).foregroundColor(.white.opacity(0.6)),
                         at: pt(mid, houseInner + outer * 0.07))
            }

            // aspetti
            for a in chart.aspects {
                guard let p1 = chart.point(a.a), let p2 = chart.point(a.b) else { continue }
                var line = Path()
                line.move(to: pt(p1.longitude, houseInner))
                line.addLine(to: pt(p2.longitude, houseInner))
                let color: Color
                switch a.name {
                case "trigono", "sestile": color = Color(red: 0.4, green: 0.65, blue: 1.0)
                case "quadrato", "opposizione": color = Color(red: 0.95, green: 0.35, blue: 0.3)
                default: color = Color.white.opacity(0.6)
                }
                ctx.stroke(line, with: .color(color.opacity(0.55)), lineWidth: 0.8)
            }

            // ascendente e medio cielo
            for (label, lon) in [("AC", chart.ascendant), ("MC", chart.midheaven), ("DC", chart.descendant), ("IC", chart.imumCoeli)] {
                ctx.draw(Text(label).font(.system(size: outer * 0.06, weight: .bold)).foregroundColor(Theme.brass),
                         at: pt(lon, outer + 0))
            }

            // pianeti, con una semplice separazione quando sono vicini
            let sorted = chart.points.sorted { $0.longitude < $1.longitude }
            var layer = 0
            var prev: Double?
            for p in sorted {
                if let pv = prev, abs(Geo.wrap180(p.longitude - pv)) < 9 { layer = min(layer + 1, 3) } else { layer = 0 }
                prev = p.longitude
                let r = planetR - CGFloat(layer) * outer * 0.075
                var tick = Path()
                tick.move(to: pt(p.longitude, signInner))
                tick.addLine(to: pt(p.longitude, signInner - outer * 0.03))
                ctx.stroke(tick, with: .color(.white.opacity(0.8)), lineWidth: 1)
                ctx.draw(Text(p.body.glyph).font(.system(size: outer * 0.085)).foregroundColor(.white), at: pt(p.longitude, r))
            }
        }
    }
}


struct PlaceCandidate: Identifiable {
    let id = UUID()
    let name: String
    let detail: String
    let lat: Double
    let lon: Double
    let tzID: String?
}
