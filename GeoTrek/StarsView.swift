import SwiftUI

// MARK: - Formattazione

func raString(_ deg: Double) -> String {
    let h = Geo.normalized(deg) / 15
    var hh = Int(h)
    var mm = (h - Double(hh)) * 60
    if mm >= 59.95 {
        hh = (hh + 1) % 24
        mm = 0
    }
    return "\(hh)h \(String(format: "%04.1f", mm))m"
}

func decString(_ deg: Double) -> String {
    (deg < 0 ? "−" : "+") + Geo.degMin(abs(deg))
}

func normalizedText(_ s: String) -> String {
    s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
}

/// Posizione dell'osservatore: GPS se disponibile, altrimenti un luogo di esempio.
func observer(_ sensors: SensorManager) -> (lat: Double, lon: Double) {
    (sensors.location?.coordinate.latitude ?? 45.0, sensors.location?.coordinate.longitude ?? 9.0)
}

// MARK: - Contenitore: Stelle e Costellazioni

struct StarsHubView: View {
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("Sezione", selection: $tab) {
                Text("Stelle").tag(0)
                Text("Costellazioni").tag(1)
                Text("Catalogo IAU").tag(2)
                Text("Antiche").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            switch tab {
            case 0: StarListView()
            case 1: ConstellationListView()
            case 2: IAUNamesView()
            default: AncientConstellationListView()
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Stelle")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Elenco delle stelle

struct StarListView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var query = ""
    @State private var sort = 0              // 0 A-Z, 1 luminosità, 2 costellazione
    @State private var onlyVisible = false

    private var filtered: [StarInfo] {
        let q = normalizedText(query).trimmingCharacters(in: .whitespaces)
        var list = StarCatalog.all
        if !q.isEmpty {
            list = list.filter { s in
                if normalizedText(s.name).contains(q) { return true }
                if normalizedText(s.designation).contains(q) { return true }
                if normalizedText(ConstellationCatalog.italianName(s.constellation)).contains(q) { return true }
                return s.variants.contains { normalizedText($0).contains(q) }
            }
        }
        if onlyVisible {
            let here = observer(sensors)
            let now = Date()
            list = list.filter { Astro.reading($0.id, date: now, lat: here.lat, lon: here.lon).apparentAlt > 0 }
        }
        switch sort {
        case 1:
            return list.sorted { $0.mag < $1.mag }
        case 2:
            return list.sorted {
                let a = ConstellationCatalog.italianName($0.constellation)
                let b = ConstellationCatalog.italianName($1.constellation)
                if a != b { return a.localizedCaseInsensitiveCompare(b) == .orderedAscending }
                return $0.mag < $1.mag
            }
        default:
            return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    var body: some View {
        let here = observer(sensors)
        let items = filtered
        List {
            Section {
                Picker("Ordina per", selection: $sort) {
                    Text("A–Z").tag(0)
                    Text("Luminosità").tag(1)
                    Text("Costellazione").tag(2)
                }
                .pickerStyle(.segmented)
                Toggle("Solo le stelle sopra l'orizzonte ora", isOn: $onlyVisible)
                    .font(.subheadline)
                    .tint(Theme.brass)
            }
            .listRowBackground(Color.white.opacity(0.05))

            Section("\(items.count) stelle con nome proprio") {
                ForEach(items) { s in
                    NavigationLink {
                        StarDetailView(star: s, lat: here.lat, lon: here.lon)
                    } label: {
                        row(s, lat: here.lat, lon: here.lon)
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $query, prompt: "Nome, variante, sigla o costellazione")
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("Nessuna stella trovata", systemImage: "sparkle.magnifyingglass",
                                       description: Text("Prova con un altro nome o con una variante."))
            }
        }
    }

    private func row(_ s: StarInfo, lat: Double, lon: Double) -> some View {
        let alt = Astro.reading(s.id, date: Date(), lat: lat, lon: lon).apparentAlt
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(s.name).font(.headline)
                Text("\(s.designation) · \(ConstellationCatalog.italianName(s.constellation))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !s.variants.isEmpty {
                    Text(s.variants.prefix(2).joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("mag \(Geo.number(s.mag, 2))").font(.footnote.monospacedDigit())
                Image(systemName: alt > 0 ? "arrow.up.right.circle.fill" : "moon.zzz")
                    .font(.caption)
                    .foregroundStyle(alt > 0 ? Theme.brass : Color.secondary)
            }
        }
    }
}

// MARK: - Scheda di una stella

struct StarDetailView: View {
    let star: StarInfo
    let lat: Double
    let lon: Double
    var date: Date = Date()
    @AppStorage("astrolabeTarget") private var astrolabeTarget = "sun"
    @AppStorage("sextantTarget") private var sextantTarget = "sun"
    @State private var message: String?

    var body: some View {
        let r = Astro.reading(star.id, date: date, lat: lat, lon: lon)
        let events = Astro.riseSet(star.id, date: date, lat: lat, lon: lon)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(star.name).font(.system(size: 32, weight: .semibold, design: .serif))
                    Text("\(star.designation) · \(ConstellationCatalog.italianName(star.constellation))")
                        .font(.subheadline)
                        .foregroundStyle(Theme.brass)
                    if !star.variants.isEmpty {
                        Text("Detta anche: " + star.variants.joined(separator: " · "))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Magnitudine", value: Geo.number(star.mag, 2))
                    LabeledContent("Ascensione retta (J2000)", value: raString(star.ra))
                    LabeledContent("Declinazione (J2000)", value: decString(star.dec))
                    Divider().overlay(Color.white.opacity(0.1))
                    LabeledContent("Altezza ora", value: Geo.degMin(r.apparentAlt))
                    LabeledContent("Azimut", value: "\(Int(r.azimuth.rounded()))° \(Geo.cardinal(r.azimuth))")
                    if let rise = events.rise { LabeledContent("Sorge", value: rise.formatted(date: .omitted, time: .shortened)) }
                    if let tr = events.transit { LabeledContent("Culmina", value: tr.formatted(date: .omitted, time: .shortened)) }
                    if let set = events.set { LabeledContent("Tramonta", value: set.formatted(date: .omitted, time: .shortened)) }
                    if events.rise == nil && events.set == nil {
                        Text(events.maxAltitude > 0 ? "Da questo luogo non tramonta mai (stella circumpolare)." : "Da questo luogo non sorge mai.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
                .card()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Etimologia").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Text(star.etymology).font(.body)
                }
                .card()

                if !star.story.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Storia e curiosità").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        Text(star.story).font(.body)
                    }
                    .card()
                }

                VStack(spacing: 10) {
                    Button {
                        astrolabeTarget = star.id
                        message = "Ora la segui nell'astrolabio"
                    } label: {
                        Label("Seguila nell'astrolabio", systemImage: "circle.hexagongrid").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    Button {
                        sextantTarget = star.id
                        message = "Impostata come bersaglio del sestante"
                    } label: {
                        Label("Usala nel sestante", systemImage: "scope").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    if let m = message {
                        Text(m).font(.caption).foregroundStyle(Theme.brass)
                    }
                }
                .controlSize(.large)
                .tint(Theme.brass)

                Text("Per i nomi, le variazioni di grafia e le etimologie esistono spesso più spiegazioni: qui è riportata quella più diffusa.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(star.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Elenco delle costellazioni

func eraSuffix(_ id: String) -> String {
    guard let st = ConstellationStories.all[id] else { return "" }
    return " · " + st.era.short
}

struct ConstellationListView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var query = ""

    private var filtered: [ConstellationInfo] {
        let q = normalizedText(query).trimmingCharacters(in: .whitespaces)
        var list = ConstellationCatalog.all
        if !q.isEmpty {
            list = list.filter {
                normalizedText($0.italian).contains(q) || normalizedText($0.latin).contains(q) || normalizedText($0.id).contains(q)
            }
        }
        return list.sorted { $0.italian.localizedCaseInsensitiveCompare($1.italian) == .orderedAscending }
    }

    var body: some View {
        let here = observer(sensors)
        let items = filtered
        List {
            Section("\(items.count) costellazioni") {
                ForEach(items) { k in
                    NavigationLink {
                        ConstellationDetailView(info: k, lat: here.lat, lon: here.lon)
                    } label: {
                        let count = StarCatalog.all.filter { $0.constellation == k.id }.count
                        VStack(alignment: .leading, spacing: 3) {
                            Text(k.italian).font(.headline)
                            Text("\(k.latin) · \(k.id)\(count > 0 ? " · \(count) stelle con nome" : "")" + eraSuffix(k.id))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $query, prompt: "Nome italiano, latino o sigla")
    }
}

// MARK: - Scheda per il Sole e la Luna

struct SunMoonDetailView: View {
    let id: String
    let lat: Double
    let lon: Double
    var date: Date = Date()

    var body: some View {
        let r = Astro.reading(id, date: date, lat: lat, lon: lon)
        let events = Astro.riseSet(id, date: date, lat: lat, lon: lon)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(Astro.name(of: id)).font(.system(size: 32, weight: .semibold, design: .serif)).card()
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Altezza", value: Geo.degMin(r.apparentAlt))
                    LabeledContent("Azimut", value: "\(Int(r.azimuth.rounded()))° \(Geo.cardinal(r.azimuth))")
                    LabeledContent("Declinazione", value: decString(r.dec))
                    if let rise = events.rise { LabeledContent("Sorge", value: rise.formatted(date: .omitted, time: .shortened)) }
                    if let tr = events.transit { LabeledContent("Culmina", value: tr.formatted(date: .omitted, time: .shortened)) }
                    if let set = events.set { LabeledContent("Tramonta", value: set.formatted(date: .omitted, time: .shortened)) }
                }
                .font(.subheadline)
                .card()
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Scheda aperta dall'astrolabio

struct SkyPickSheet: View {
    let pick: SkyPick
    let lat: Double
    let lon: Double
    let date: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch pick.kind {
                case .star:
                    if let s = StarCatalog.byID[pick.key] {
                        StarDetailView(star: s, lat: lat, lon: lon, date: date)
                    } else {
                        Text("Stella non trovata")
                    }
                case .constellation:
                    if let k = ConstellationCatalog.byID[pick.key] {
                        ConstellationDetailView(info: k, lat: lat, lon: lon, date: date)
                    } else {
                        Text("Costellazione non trovata")
                    }
                case .sun, .moon:
                    SunMoonDetailView(id: pick.key, lat: lat, lon: lon, date: date)
                case .planet:
                    if let p = Planet(rawValue: pick.key) {
                        PlanetDetailView(planet: p, lat: lat, lon: lon, date: date)
                    } else {
                        Text("Pianeta non trovato")
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } }
            }
        }
    }
}
