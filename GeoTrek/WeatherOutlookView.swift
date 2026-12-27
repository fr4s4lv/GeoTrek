import SwiftUI
import Charts

/// Tendenza del tempo ricavata dalla pressione: la regola del barometrista, in parole semplici.
struct WeatherOutlookView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var weather: WeatherService

    private struct Verdict {
        var title: String
        var detail: String
        var symbol: String
        var warning: Bool
    }

    /// Serie usata: quella del sensore se copre almeno un'ora, altrimenti quella scaricata da Internet.
    private var samples: [PressureSample] {
        let local = sensors.pressureHistory
        if let f = local.first, let l = local.last, l.date.timeIntervalSince(f.date) >= 3600 { return local }
        return weather.history
    }

    private var usingSensor: Bool {
        let local = sensors.pressureHistory
        if let f = local.first, let l = local.last { return l.date.timeIntervalSince(f.date) >= 3600 }
        return false
    }

    private func verdict(level: Double, trend: PressureTrendInfo?) -> Verdict {
        guard let t = trend else {
            if level >= 1020 { return Verdict(title: "Alta pressione", detail: "Di norma significa tempo stabile e sereno, ma manca ancora la tendenza delle ultime ore.", symbol: "sun.max.fill", warning: false) }
            if level < 1000 { return Verdict(title: "Bassa pressione", detail: "Di norma significa cielo variabile o perturbato. Serve la tendenza delle ultime ore per capire se peggiora.", symbol: "cloud.rain.fill", warning: false) }
            return Verdict(title: "Pressione nella norma", detail: "Serve la tendenza delle ultime ore per fare una previsione.", symbol: "cloud.sun.fill", warning: false)
        }
        let d = t.delta3h
        if d < -3.5 {
            return Verdict(title: "Peggioramento probabile",
                           detail: "La pressione cala molto in fretta: nelle prossime ore sono probabili vento, nuvole e precipitazioni, in quota anche temporali. Meglio scendere o non salire sulle creste.",
                           symbol: "cloud.bolt.rain.fill", warning: true)
        }
        if d < -1 {
            return Verdict(title: "Tempo in peggioramento",
                           detail: "La pressione scende: nelle prossime 6–12 ore aumentano le nuvole e il rischio di pioggia.",
                           symbol: "cloud.rain.fill", warning: level < 1010)
        }
        if d < 1 {
            if level >= 1020 { return Verdict(title: "Tempo stabile e sereno", detail: "Pressione alta e stabile: probabile bel tempo.", symbol: "sun.max.fill", warning: false) }
            if level < 1005 { return Verdict(title: "Variabile", detail: "Pressione bassa ma stabile: cielo variabile, possibili rovesci isolati.", symbol: "cloud.sun.rain.fill", warning: false) }
            return Verdict(title: "Tempo invariato", detail: "Pressione stabile: le condizioni attuali dovrebbero proseguire.", symbol: "cloud.sun.fill", warning: false)
        }
        if d < 3.5 {
            return Verdict(title: "Tempo in miglioramento", detail: "La pressione sale: le nuvole tendono a diradarsi.", symbol: "sun.haze.fill", warning: false)
        }
        return Verdict(title: "Miglioramento rapido",
                       detail: "La pressione sale in fretta: dopo una perturbazione può portare schiarite ma anche vento forte e aria più fredda.",
                       symbol: "wind", warning: false)
    }

    var body: some View {
        let list = samples
        let level = list.last?.value ?? weather.pressureMSL
        let trend = pressureTrend(list)
        return ScrollView {
            VStack(spacing: 14) {
                if let level {
                    let v = verdict(level: level, trend: trend)
                    verdictCard(v)
                    pressureCard(level, trend)
                    if list.count > 2 { chartCard(list) }
                    if v.warning { adviceCard }
                } else {
                    VStack(spacing: 8) {
                        if weather.isLoading { ProgressView() }
                        Text(weather.failed ? "Non riesco a scaricare i dati. Controlla la connessione." : "Sto raccogliendo la pressione…")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 40)
                }
                noteCard
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Previsione dal barometro")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { weather.refresh(for: sensors.location) }
    }

    // MARK: Schede

    private func verdictCard(_ v: Verdict) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: v.symbol)
                .font(.system(size: 38))
                .foregroundStyle(v.warning ? Theme.signal : Theme.brass)
                .frame(width: 54)
            VStack(alignment: .leading, spacing: 6) {
                Text(v.title).font(.title3.weight(.semibold))
                Text(v.detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(v.warning ? Theme.signal.opacity(0.8) : Color.clear, lineWidth: 2))
    }

    private func pressureCard(_ level: Double, _ trend: PressureTrendInfo?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pressione al livello del mare").font(.footnote).foregroundStyle(.secondary)
            Text("\(Geo.number(level, 1)) hPa")
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit()
            if let t = trend {
                Label("\(t.label): \(t.delta3h >= 0 ? "+" : "")\(Geo.number(t.delta3h, 1)) hPa in 3 ore", systemImage: t.symbol)
                    .font(.subheadline)
                    .foregroundStyle(Theme.brass)
            } else {
                Text("Tendenza non ancora disponibile.").font(.caption).foregroundStyle(.secondary)
            }
            Text(usingSensor ? "Dati del sensore del telefono." : "Dati scaricati da Internet (Open-Meteo) per la tua posizione.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func chartCard(_ list: [PressureSample]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ultime ore (hPa)").font(.footnote).foregroundStyle(.secondary)
            Chart(list) { s in
                LineMark(x: .value("Ora", s.date), y: .value("hPa", s.value))
                    .foregroundStyle(Theme.brass)
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 140)
        }
        .card()
    }

    private var adviceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Cosa fare in montagna", systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.signal)
            Text("Valuta di accorciare l'itinerario, evita creste, cime e tratti esposti, e tieni a portata di mano vestiti impermeabili. Con i primi tuoni scendi di quota e allontanati da punti isolati.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private var noteCard: some View {
        Text("Previsione indicativa basata solo sull'andamento della pressione: non sostituisce i bollettini meteo ufficiali e il giudizio sul posto. Un calo di oltre 3,5 hPa in 3 ore è il segnale classico di una perturbazione in arrivo.")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}
