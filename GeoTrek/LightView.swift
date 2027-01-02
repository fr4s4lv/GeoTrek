import SwiftUI

/// Luce del giorno: alba, ora dorata, ora blu, tramonto e crepuscoli, con il tempo che manca.
struct LightView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var date = Date()
    @State private var day: SunDay?
    @State private var now = Date()
    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private struct Ev: Identifiable {
        let id = UUID()
        let time: Date
        let label: String
        let symbol: String
    }

    private func hhmm(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

    private func left(_ s: TimeInterval) -> String {
        let m = Int(s / 60)
        return m >= 60 ? "\(m / 60) h \(String(format: "%02d", m % 60)) min" : "\(m) min"
    }

    private func events(_ d: SunDay) -> [Ev] {
        var out: [Ev] = []
        func add(_ t: Date?, _ l: String, _ s: String) { if let t { out.append(Ev(time: t, label: l, symbol: s)) } }
        add(d.astronomical.rising, "Inizio crepuscolo astronomico", "moon.stars")
        add(d.nautical.rising, "Inizio crepuscolo nautico", "moon.stars")
        add(d.deepBlue.rising, "Ora blu del mattino (inizio)", "drop.fill")
        add(d.blue.rising, "Ora dorata del mattino (inizio)", "sun.horizon.fill")
        add(d.sunrise, "Alba", "sunrise.fill")
        add(d.golden.rising, "Fine ora dorata del mattino", "sun.horizon.fill")
        add(d.noon, "Mezzogiorno solare", "sun.max.fill")
        add(d.golden.setting, "Ora dorata della sera (inizio)", "sun.horizon.fill")
        add(d.sunset, "Tramonto", "sunset.fill")
        add(d.blue.setting, "Ora blu della sera (inizio)", "drop.fill")
        add(d.deepBlue.setting, "Fine ora blu", "drop.fill")
        add(d.nautical.setting, "Fine crepuscolo nautico", "moon.stars")
        add(d.astronomical.setting, "Fine crepuscolo astronomico", "moon.stars")
        return out.sorted { $0.time < $1.time }
    }

    var body: some View {
        let today = Calendar.current.isDate(date, inSameDayAs: now)
        ScrollView {
            VStack(spacing: 14) {
                DatePicker("Giorno", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .card()
                if let d = day {
                    let evs = events(d)
                    if today, let rise = d.sunrise, let set = d.sunset {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(now < rise ? "L'alba è tra \(left(rise.timeIntervalSince(now)))"
                                 : now < set ? "Al tramonto mancano \(left(set.timeIntervalSince(now)))"
                                 : "Il Sole è tramontato da \(left(now.timeIntervalSince(set)))")
                                .font(.title3.weight(.semibold))
                            if let n = evs.first(where: { $0.time > now }) {
                                Text("Prossimo: \(n.label) alle \(hhmm(n.time)) (tra \(left(n.time.timeIntervalSince(now))))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Momenti della giornata").font(.footnote).foregroundStyle(.secondary)
                        ForEach(evs) { e in
                            let past = today && e.time < now
                            HStack {
                                Image(systemName: e.symbol).frame(width: 24).foregroundStyle(past ? Color.secondary : Theme.brass)
                                Text(e.label).foregroundStyle(past ? Color.secondary : Color.primary)
                                Spacer()
                                Text(hhmm(e.time)).monospacedDigit()
                            }
                        }
                        if evs.isEmpty { Text("Alle latitudini polari in questa data il Sole non tramonta o non sorge.") }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                    Text("Ora dorata: Sole tra −4° e +6° sull'orizzonte. Ora blu: tra −4° e −8°. Gli orari sono quelli del luogo in cui ti trovi.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("In attesa del segnale GPS…").foregroundStyle(.secondary).padding(.top, 40)
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Luce del giorno")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(timer) { now = $0 }
        .onAppear(perform: recompute)
        .onChange(of: date) { _, _ in recompute() }
        .onChange(of: sensors.location?.coordinate.latitude) { _, _ in recompute() }
    }

    private func recompute() {
        guard let l = sensors.location else { return }
        day = SunDay.compute(date: date, lat: l.coordinate.latitude, lon: l.coordinate.longitude)
    }
}
