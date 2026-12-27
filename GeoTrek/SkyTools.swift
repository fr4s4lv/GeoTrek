import SwiftUI

/// Oggetto da raggiungere nel planetario («Cerca e vai a»).
struct GoTarget: Identifiable, Equatable {
    let kind: SkyPick.Kind
    let key: String
    let name: String
    var id: String { "\(kind)-\(key)" }

    /// Altezza e azimut nell'istante `jd`.
    func horizontal(jd: Double, lat: Double, lon: Double) -> (alt: Double, az: Double)? {
        var ra = 0.0
        var dec = 0.0
        switch kind {
        case .star:
            guard let s = StarCatalog.byID[key] else { return nil }
            let p = Astro.starPosition(ra: s.ra, dec: s.dec, jd: jd)
            ra = p.ra; dec = p.dec
        case .constellation:
            guard let c = ConstellationCatalog.byID[key] else { return nil }
            let p = Astro.starPosition(ra: c.ra, dec: c.dec, jd: jd)
            ra = p.ra; dec = p.dec
        case .sun, .moon, .planet:
            let e = Astro.equatorial(of: key, jd: jd)
            ra = e.ra; dec = e.dec
        }
        let h = Astro.horizontal(ra: ra, dec: dec, jd: jd, lat: lat, lon: lon)
        return (h.alt, h.az)
    }
}

/// Elenco ricercabile: Sole, Luna, pianeti, stelle e costellazioni.
struct GoToSheet: View {
    let onSelect: (GoTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var all: [GoTarget] {
        var list: [GoTarget] = [GoTarget(kind: .sun, key: "sun", name: "Sole"), GoTarget(kind: .moon, key: "moon", name: "Luna")]
        for p in Planet.allCases where p != .earth && p != .pluto {
            list.append(GoTarget(kind: .planet, key: p.rawValue, name: p.italian))
        }
        for s in StarCatalog.all.sorted(by: { $0.mag < $1.mag }) {
            list.append(GoTarget(kind: .star, key: s.id, name: s.name))
        }
        for k in ConstellationCatalog.all {
            list.append(GoTarget(kind: .constellation, key: k.id, name: k.italian))
        }
        return list
    }

    private var results: [GoTarget] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Array(all.prefix(60)) }
        return all.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    private func subtitle(_ t: GoTarget) -> String {
        switch t.kind {
        case .sun, .moon: return "Astro"
        case .planet: return "Pianeta"
        case .star: return "Stella"
        case .constellation: return "Costellazione"
        }
    }

    var body: some View {
        NavigationStack {
            List(results) { t in
                Button {
                    onSelect(t)
                    dismiss()
                } label: {
                    HStack {
                        Text(t.name)
                        Spacer()
                        Text(subtitle(t)).font(.caption).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $query, prompt: "Cerca una stella, un pianeta, una costellazione")
            .navigationTitle("Vai a")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
        }
    }
}

/// Velocità del tempo del planetario.
struct TimeSpeed: Identifiable, Equatable {
    let id: String
    let label: String
    let scale: Double      // secondi simulati per secondo reale

    static let all: [TimeSpeed] = [
        TimeSpeed(id: "b3", label: "−1 giorno al secondo", scale: -86400),
        TimeSpeed(id: "b2", label: "−1 ora al secondo", scale: -3600),
        TimeSpeed(id: "b1", label: "−1 minuto al secondo", scale: -60),
        TimeSpeed(id: "p", label: "Pausa", scale: 0),
        TimeSpeed(id: "f1", label: "+1 minuto al secondo", scale: 60),
        TimeSpeed(id: "f2", label: "+1 ora al secondo", scale: 3600),
        TimeSpeed(id: "f3", label: "+1 giorno al secondo", scale: 86400)
    ]
}
