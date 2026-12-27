import SwiftUI
import Charts

/// Calcolo degli eventi del Sole in un giorno: alba, tramonto, crepuscoli, ora dorata e ora blu.
struct SunDay {
    struct Crossing {
        var rising: Date?     // quando la quota sale oltre la soglia
        var setting: Date?    // quando scende sotto la soglia
    }
    struct Sample: Identifiable {
        let id: Int
        let date: Date
        let altitude: Double
    }

    var sunrise: Date?
    var sunset: Date?
    var noon: Date?
    var maxAltitude: Double
    var minAltitude: Double
    var civil: Crossing
    var nautical: Crossing
    var astronomical: Crossing
    var golden: Crossing        // Sole a +6°
    var blue: Crossing          // Sole a −4°
    var deepBlue: Crossing      // Sole a −8°
    var samples: [Sample]

    var dayLength: TimeInterval? {
        if let r = sunrise, let s = sunset, s > r { return s.timeIntervalSince(r) }
        if sunrise == nil, sunset == nil { return maxAltitude > -0.833 ? 86400 : 0 }
        return nil
    }

    static func compute(date: Date, lat: Double, lon: Double) -> SunDay {
        let start = Calendar.current.startOfDay(for: date)
        var alts: [Double] = []
        alts.reserveCapacity(1441)
        for minute in 0...1440 {
            let t = start.addingTimeInterval(Double(minute) * 60)
            let jd = Astro.julianDate(t)
            let e = Astro.equatorial(of: "sun", jd: jd)
            alts.append(Astro.horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon).alt)
        }
        func crossing(_ threshold: Double) -> Crossing {
            var c = Crossing()
            for minute in 1...1440 {
                let p = alts[minute - 1]
                let a = alts[minute]
                let t = start.addingTimeInterval(Double(minute) * 60)
                if p < threshold && a >= threshold && c.rising == nil { c.rising = t }
                if p >= threshold && a < threshold && c.setting == nil { c.setting = t }
            }
            return c
        }
        var maxAlt = -90.0
        var minAlt = 90.0
        var noonMinute = 0
        for (i, a) in alts.enumerated() {
            if a > maxAlt { maxAlt = a; noonMinute = i }
            if a < minAlt { minAlt = a }
        }
        let horizon = crossing(-0.833)
        var samples: [Sample] = []
        var i = 0
        while i <= 1440 {
            samples.append(Sample(id: i, date: start.addingTimeInterval(Double(i) * 60), altitude: alts[i]))
            i += 10
        }
        return SunDay(sunrise: horizon.rising, sunset: horizon.setting,
                      noon: maxAlt > -0.833 ? start.addingTimeInterval(Double(noonMinute) * 60) : nil,
                      maxAltitude: maxAlt, minAltitude: minAlt,
                      civil: crossing(-6), nautical: crossing(-12), astronomical: crossing(-18),
                      golden: crossing(6), blue: crossing(-4), deepBlue: crossing(-8),
                      samples: samples)
    }
}

private func hhmm(_ d: Date?) -> String {
    guard let d else { return "–" }
    return d.formatted(date: .omitted, time: .shortened)
}

private func interval(_ a: Date?, _ b: Date?) -> String {
    guard let a, let b else { return "–" }
    return "\(hhmm(a)) – \(hhmm(b))"
}

/// Strumento «Sole»: alba, tramonto, crepuscoli, ora dorata e ora blu.
struct SunView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var date = Date()
    @State private var day: SunDay?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                DatePicker("Giorno", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .card()
                if let l = sensors.location {
                    nowCard(l.coordinate.latitude, l.coordinate.longitude)
                }
                if let d = day {
                    mainCard(d)
                    chartCard(d)
                    twilightCard(d)
                    lightCard(d)
                } else {
                    Text("In attesa del segnale GPS…")
                        .foregroundStyle(.secondary)
                        .padding(.top, 30)
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Sole")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: key) { recompute() }
    }

    private var key: String {
        let c = sensors.location?.coordinate
        let lat = Int(((c?.latitude ?? 0) * 20).rounded())
        let lon = Int(((c?.longitude ?? 0) * 20).rounded())
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return "\(lat)|\(lon)|\(day)|\(c == nil)"
    }

    private func recompute() {
        guard let l = sensors.location else { day = nil; return }
        let lat = l.coordinate.latitude
        let lon = l.coordinate.longitude
        let when = date
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                SunDay.compute(date: when, lat: lat, lon: lon)
            }.value
            day = result
        }
    }

    // MARK: Ora

    private func nowCard(_ lat: Double, _ lon: Double) -> some View {
        TimelineView(.periodic(from: .now, by: 20)) { context in
            let jd = Astro.julianDate(context.date)
            let e = Astro.equatorial(of: "sun", jd: jd)
            let h = Astro.horizontal(ra: e.ra, dec: e.dec, jd: jd, lat: lat, lon: lon)
            VStack(alignment: .leading, spacing: 6) {
                Text("Il Sole adesso").font(.footnote).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Geo.number(h.alt, 1))°")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("sull'orizzonte").foregroundStyle(.secondary)
                }
                Text("Direzione \(Geo.number(h.az))° (\(Geo.cardinal(h.az)))")
                    .font(.subheadline)
                if h.alt < -0.833 {
                    Text("Il Sole è sotto l'orizzonte.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .card()
        }
    }

    // MARK: Alba e tramonto

    private func mainCard(_ d: SunDay) -> some View {
        VStack(spacing: 12) {
            HStack {
                bigTime("Alba", d.sunrise, "sunrise.fill")
                Spacer()
                bigTime("Mezzogiorno", d.noon, "sun.max.fill")
                Spacer()
                bigTime("Tramonto", d.sunset, "sunset.fill")
            }
            if d.sunrise == nil && d.sunset == nil {
                Text(d.maxAltitude > -0.833 ? "In questo giorno il Sole non tramonta (giorno polare)." : "In questo giorno il Sole non sorge (notte polare).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let len = d.dayLength {
                let h = Int(len) / 3600
                let m = (Int(len) % 3600) / 60
                Divider()
                HStack {
                    Text("Durata del giorno").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(h) h \(m) min").monospacedDigit()
                }
                .font(.subheadline)
                HStack {
                    Text("Altezza massima").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Geo.number(d.maxAltitude, 1))°").monospacedDigit()
                }
                .font(.subheadline)
            }
        }
        .card()
    }

    private func bigTime(_ title: String, _ time: Date?, _ symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.title2).foregroundStyle(Theme.brass)
            Text(hhmm(time)).font(.title3.weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Grafico

    private func chartCard(_ d: SunDay) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Altezza del Sole nella giornata (gradi)").font(.footnote).foregroundStyle(.secondary)
            Chart {
                ForEach(d.samples) { s in
                    LineMark(x: .value("Ora", s.date), y: .value("Gradi", s.altitude))
                        .foregroundStyle(Theme.brass)
                }
                RuleMark(y: .value("Orizzonte", 0))
                    .foregroundStyle(Color.white.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                if Calendar.current.isDateInToday(date) {
                    RuleMark(x: .value("Adesso", Date()))
                        .foregroundStyle(Theme.signal)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.hour())
                }
            }
            .frame(height: 150)
        }
        .card()
    }

    // MARK: Crepuscoli

    private func twilightCard(_ d: SunDay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Crepuscoli").font(.footnote).foregroundStyle(.secondary)
            twilightRow("Astronomico (−18°)", d.astronomical, "Cielo completamente buio")
            twilightRow("Nautico (−12°)", d.nautical, "Si distingue l'orizzonte in mare")
            twilightRow("Civile (−6°)", d.civil, "Si legge ancora all'aperto")
        }
        .card()
    }

    private func twilightRow(_ title: String, _ c: SunDay.Crossing, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.subheadline.weight(.medium))
                Spacer()
                Text("\(hhmm(c.rising))  ·  \(hhmm(c.setting))")
                    .font(.subheadline.monospacedDigit())
            }
            Text("Inizio mattina · fine sera. " + note)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Luce per fotografare

    private func lightCard(_ d: SunDay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Luce per fotografare").font(.footnote).foregroundStyle(.secondary)
            HStack {
                Text("Ora dorata, mattina").font(.subheadline)
                Spacer()
                Text(interval(d.blue.rising, d.golden.rising)).font(.subheadline.monospacedDigit())
            }
            HStack {
                Text("Ora dorata, sera").font(.subheadline)
                Spacer()
                Text(interval(d.golden.setting, d.blue.setting)).font(.subheadline.monospacedDigit())
            }
            HStack {
                Text("Ora blu, mattina").font(.subheadline)
                Spacer()
                Text(interval(d.deepBlue.rising, d.blue.rising)).font(.subheadline.monospacedDigit())
            }
            HStack {
                Text("Ora blu, sera").font(.subheadline)
                Spacer()
                Text(interval(d.blue.setting, d.deepBlue.setting)).font(.subheadline.monospacedDigit())
            }
            Text("Ora dorata: Sole tra −4° e +6°, luce calda e radente. Ora blu: Sole tra −8° e −4°, cielo azzurro intenso.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }
}
