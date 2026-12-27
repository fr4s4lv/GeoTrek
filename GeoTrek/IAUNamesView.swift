import SwiftUI

// MARK: - Elenco dei nomi IAU

struct IAUNamesView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var query = ""
    @State private var scope = 0            // 0 tutti, 1 tradizionali, 2 NameExoWorlds
    @State private var sort = 0             // 0 A–Z, 1 costellazione, 2 origine
    @State private var origin = ""

    private func norm(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
    }

    private var filtered: [IAUName] {
        let q = norm(query).trimmingCharacters(in: .whitespaces)
        var list = IAUCatalog.all
        if scope == 1 { list = list.filter { !$0.isExoWorlds } }
        if scope == 2 { list = list.filter { $0.isExoWorlds } }
        if !origin.isEmpty { list = list.filter { $0.origin == origin } }
        if !q.isEmpty {
            list = list.filter {
                norm($0.name).contains(q) || norm($0.designation).contains(q) || norm($0.constellationItalian).contains(q)
                    || norm($0.constellationLatin).contains(q) || norm($0.origin).contains(q) || norm($0.note).contains(q)
            }
        }
        switch sort {
        case 1:
            return list.sorted {
                if $0.constellationItalian != $1.constellationItalian {
                    return $0.constellationItalian.localizedCaseInsensitiveCompare($1.constellationItalian) == .orderedAscending
                }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case 2:
            return list.sorted {
                if $0.origin != $1.origin { return $0.origin.localizedCaseInsensitiveCompare($1.origin) == .orderedAscending }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        default:
            return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    var body: some View {
        let items = filtered
        let lat = sensors.location?.coordinate.latitude ?? 45.0
        let lon = sensors.location?.coordinate.longitude ?? 9.0
        List {
            Section {
                Picker("Elenco", selection: $scope) {
                    Text("Tutti").tag(0)
                    Text("Tradizionali").tag(1)
                    Text("NameExoWorlds").tag(2)
                }
                .pickerStyle(.segmented)
                Picker("Ordina per", selection: $sort) {
                    Text("A–Z").tag(0)
                    Text("Costellazione").tag(1)
                    Text("Origine").tag(2)
                }
                .pickerStyle(.segmented)
                Picker("Origine del nome", selection: $origin) {
                    Text("Tutte le origini").tag("")
                    ForEach(IAUCatalog.origins, id: \.self) { Text($0).tag($0) }
                }
                .font(.subheadline)
            } footer: {
                Text("«Tradizionali»: nomi storici. «NameExoWorlds»: nomi scelti dal pubblico nelle campagne IAU 2015, 2019 e 2022 per stelle con pianeti.")
            }
            .listRowBackground(Color.white.opacity(0.05))

            Section("\(items.count) nomi") {
                ForEach(items) { n in
                    NavigationLink {
                        IAUNameDetailView(entry: n, lat: lat, lon: lon)
                    } label: {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(n.name).font(.headline)
                                Text("\(n.designation) · \(n.constellationItalian)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 3) {
                                Text(n.origin).font(.caption2).foregroundStyle(Theme.brass)
                                if !n.starID.isEmpty {
                                    Image(systemName: "location.north.line").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $query, prompt: "Cerca nel catalogo IAU")
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("Nessun nome trovato", systemImage: "sparkle.magnifyingglass")
            }
        }
    }
}

// MARK: - Scheda

struct IAUNameDetailView: View {
    let entry: IAUName
    let lat: Double
    let lon: Double

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.name).font(.system(size: 32, weight: .semibold, design: .serif))
                    Text("\(entry.designation) · \(entry.constellationItalian)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.brass)
                    Text(entry.isExoWorlds ? "Campagna NameExoWorlds \(entry.exoYear)" : "Nome tradizionale riconosciuto dalla IAU")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Origine del nome", value: entry.origin)
                    LabeledContent("Costellazione", value: "\(entry.constellationItalian) (\(entry.constellationLatin))")
                    LabeledContent("Designazione", value: entry.designation)
                }
                .font(.subheadline)
                .card()

                if !entry.note.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Etimologia e storia (testo originale in inglese)")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(entry.note).font(.body)
                    }
                    .card()
                }

                if let star = StarCatalog.byID[entry.starID] {
                    NavigationLink {
                        StarDetailView(star: star, lat: lat, lon: lon)
                    } label: {
                        Label("Posizione in cielo, orari e storia in italiano", systemImage: "location.north.line")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(Theme.brass)
                } else {
                    Text("Questo nome non è ancora nel catalogo con coordinate, quindi non è disegnato su astrolabio e planetario.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("Elenco dei nomi: IAU Working Group on Star Names. Testi: Wikipedia, «List of proper names of stars», licenza CC BY-SA 4.0.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(entry.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
