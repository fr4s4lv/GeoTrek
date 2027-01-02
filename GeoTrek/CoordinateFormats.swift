import MapKit
import SwiftData
import SwiftUI
import UIKit

/// Formati di coordinate usati in escursionismo, soccorso e radioamatori.
enum CoordFormats {
    struct UTM {
        var zone: Int
        var band: String
        var easting: Double
        var northing: Double
        var north: Bool
    }

    private static let bands = Array("CDEFGHJKLMNPQRSTUVWX")

    // MARK: UTM

    static func utm(lat: Double, lon: Double) -> UTM? {
        guard lat >= -80, lat <= 84 else { return nil }
        var zone = Int(floor((lon + 180) / 6)) + 1
        zone = max(1, min(60, zone))
        // eccezioni di Norvegia e Svalbard
        if lat >= 56, lat < 64, lon >= 3, lon < 12 { zone = 32 }
        if lat >= 72, lat < 84 {
            if lon >= 0, lon < 9 { zone = 31 }
            else if lon >= 9, lon < 21 { zone = 33 }
            else if lon >= 21, lon < 33 { zone = 35 }
            else if lon >= 33, lon < 42 { zone = 37 }
        }
        let lon0 = Double((zone - 1) * 6 - 180 + 3)

        let a = 6378137.0
        let f = 1.0 / 298.257223563
        let k0 = 0.9996
        let n = f / (2 - f)
        let n2 = n * n
        let n3 = n2 * n
        let n4 = n3 * n
        let bigA = a / (1 + n) * (1 + n2 / 4 + n4 / 64)
        let alpha1 = n / 2 - 2 * n2 / 3 + 5 * n3 / 16
        let alpha2 = 13 * n2 / 48 - 3 * n3 / 5
        let alpha3 = 61 * n3 / 240

        let phi = lat * Double.pi / 180
        let dl = (lon - lon0) * Double.pi / 180
        let c = 2 * n.squareRoot() / (1 + n)
        let sinPhi = sin(phi)
        let t = sinh(atanh(sinPhi) - c * atanh(c * sinPhi))
        let xiP = atan2(t, cos(dl))
        let etaP = atanh(sin(dl) / (1 + t * t).squareRoot())

        var xi = xiP
        var eta = etaP
        let alphas = [alpha1, alpha2, alpha3]
        for j in 1...3 {
            let aj = alphas[j - 1]
            let jj = Double(j)
            xi += aj * sin(2 * jj * xiP) * cosh(2 * jj * etaP)
            eta += aj * cos(2 * jj * xiP) * sinh(2 * jj * etaP)
        }
        let easting = 500000 + k0 * bigA * eta
        var northing = k0 * bigA * xi
        let north = lat >= 0
        if !north { northing += 10000000 }

        let bandIndex = max(0, min(bands.count - 1, Int(floor((lat + 80) / 8))))
        return UTM(zone: zone, band: String(bands[bandIndex]), easting: easting, northing: northing, north: north)
    }

    static func utmString(lat: Double, lon: Double) -> String {
        guard let u = utm(lat: lat, lon: lon) else { return "Fuori dall'area UTM (oltre 84° N / 80° S)" }
        let e = Int(u.easting.rounded())
        let n = Int(u.northing.rounded())
        return "\(u.zone)\(u.band)  \(e) E  \(n) N"
    }

    // MARK: MGRS

    static func mgrsString(lat: Double, lon: Double) -> String {
        guard let u = utm(lat: lat, lon: lon) else { return "Non disponibile ai poli" }
        let columnSets = ["ABCDEFGH", "JKLMNPQR", "STUVWXYZ"].map { Array($0) }
        let rows = Array("ABCDEFGHJKLMNPQRSTUV")
        let set = (u.zone - 1) % 3
        let col = max(0, min(7, Int(u.easting / 100000) - 1))
        let rowOffset = (u.zone % 2 == 0) ? 5 : 0
        let row = (Int(u.northing / 100000) + rowOffset) % 20
        let e = Int(u.easting.rounded()) % 100000
        let n = Int(u.northing.rounded()) % 100000
        let letters = String(columnSets[set][col]) + String(rows[row])
        return "\(u.zone)\(u.band) \(letters) " + String(format: "%05d %05d", e, n)
    }

    // MARK: Maidenhead

    static func maidenhead(lat: Double, lon: Double) -> String {
        let upper = Array("ABCDEFGHIJKLMNOPQR")
        let lower = Array("abcdefghijklmnopqrstuvwx")
        let lo = max(0, min(359.999999, lon + 180))
        let la = max(0, min(179.999999, lat + 90))
        let fieldLon = Int(lo / 20)
        let fieldLat = Int(la / 10)
        let squareLon = Int((lo - Double(fieldLon) * 20) / 2)
        let squareLat = Int(la - Double(fieldLat) * 10)
        let subLon = Int((lo - Double(fieldLon) * 20 - Double(squareLon) * 2) * 12)
        let subLat = Int((la - Double(fieldLat) * 10 - Double(squareLat)) * 24)
        var s = String(upper[fieldLon]) + String(upper[fieldLat])
        s += String(squareLon) + String(squareLat)
        s += String(lower[max(0, min(23, subLon))]) + String(lower[max(0, min(23, subLat))])
        return s
    }

    // MARK: Plus Code (Open Location Code, 10 cifre)

    static func plusCode(lat: Double, lon: Double) -> String {
        let alphabet = Array("23456789CFGHJMPQRVWX")
        let la = max(0, min(180 - 1e-9, lat + 90))
        let lo = max(0, min(360 - 1e-9, lon + 180))
        var latInt = Int(floor(la * 8000))
        var lonInt = Int(floor(lo * 8000))
        var latDigits: [Int] = []
        var lonDigits: [Int] = []
        for _ in 0..<5 {
            latDigits.insert(latInt % 20, at: 0)
            lonDigits.insert(lonInt % 20, at: 0)
            latInt /= 20
            lonInt /= 20
        }
        var code = ""
        for i in 0..<5 {
            code.append(alphabet[latDigits[i]])
            code.append(alphabet[lonDigits[i]])
            if i == 3 { code.append("+") }
        }
        return code
    }

    // MARK: Gradi e minuti decimali

    static func degreesMinutes(_ value: Double, plus: String, minus: String) -> String {
        let hemi = value >= 0 ? plus : minus
        let v = abs(value)
        let d = Int(v)
        let m = (v - Double(d)) * 60
        return "\(d)° " + String(format: "%06.3f", m) + "′ " + hemi
    }

    /// Righe pronte da mostrare: (nome del formato, valore).
    static func all(lat: Double, lon: Double) -> [(String, String)] {
        var rows: [(String, String)] = []
        rows.append(("Gradi decimali", Geo.plain(lat, lon)))
        rows.append(("Gradi, primi, secondi", Geo.latString(lat, format: 1) + "  " + Geo.lonString(lon, format: 1)))
        rows.append(("Gradi e minuti decimali",
                     degreesMinutes(lat, plus: "N", minus: "S") + "  " + degreesMinutes(lon, plus: "E", minus: "O")))
        rows.append(("UTM (WGS 84)", utmString(lat: lat, lon: lon)))
        rows.append(("MGRS / NATO", mgrsString(lat: lat, lon: lon)))
        rows.append(("Plus Code", plusCode(lat: lat, lon: lon)))
        rows.append(("Locatore Maidenhead", maidenhead(lat: lat, lon: lon)))
        return rows
    }

    static func mapsLink(lat: Double, lon: Double) -> String {
        "https://maps.apple.com/?ll=" + String(format: "%.6f,%.6f", lat, lon) + "&q=Posizione"
    }
}

/// Elenco dei formati con pulsante per copiare ciascuno.
struct CoordinateRows: View {
    let lat: Double
    let lon: Double
    @State private var copied: String?

    var body: some View {
        let rows = CoordFormats.all(lat: lat, lon: lon)
        return VStack(spacing: 10) {
            ForEach(rows, id: \.0) { row in
                rowView(title: row.0, value: row.1)
            }
        }
    }

    private func rowView(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button {
                    UIPasteboard.general.string = value
                    copied = title
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Label(copied == title ? "Copiato" : "Copia", systemImage: copied == title ? "checkmark" : "doc.on.doc")
                        .font(.caption)
                }
            }
            Text(value)
                .font(.system(.body, design: .monospaced, weight: .medium))
                .textSelection(.enabled)
        }
        .card()
    }
}

/// Strumento: la posizione attuale in tutti i formati.
struct CoordinateFormatsView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.modelContext) private var context
    @State private var query = ""
    @State private var hits: [MKMapItem] = []
    @State private var chosen: MKMapItem?
    @State private var message: String?
    @State private var searching = false

    private var shownCoordinate: CLLocationCoordinate2D? {
        chosen?.placemark.coordinate ?? sensors.location?.coordinate
    }

    private func search() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        message = nil
        hits = []
        chosen = nil
        // coordinate scritte a mano: "41,9028 12,4964"
        let cleaned = text.replacingOccurrences(of: ",", with: ".")
        let nums = cleaned.components(separatedBy: CharacterSet(charactersIn: "-0123456789.").inverted).filter { !$0.isEmpty }.compactMap { Double($0) }
        if nums.count == 2, abs(nums[0]) <= 90, abs(nums[1]) <= 180, text.range(of: "[A-Za-z]{3,}", options: .regularExpression) == nil {
            let pm = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: nums[0], longitude: nums[1]))
            let item = MKMapItem(placemark: pm)
            item.name = "Coordinate inserite"
            chosen = item
            return
        }
        searching = true
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = text
        MKLocalSearch(request: req).start { resp, error in
            DispatchQueue.main.async {
                searching = false
                if error != nil && resp == nil { message = "Ricerca non riuscita: serve la connessione a internet."; return }
                let items = resp?.mapItems ?? []
                if items.isEmpty { message = "Nessun luogo trovato."; return }
                if items.count == 1 { chosen = items[0] } else { hits = Array(items.prefix(8)) }
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Cerca un luogo o scrivi le coordinate", text: $query)
                        .submitLabel(.search)
                        .onSubmit(search)
                    if searching { ProgressView() }
                }
                .padding(12)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                if let m = message { Text(m).foregroundStyle(.secondary) }
                ForEach(hits, id: \.self) { item in
                    Button {
                        chosen = item
                        hits = []
                    } label: {
                        HStack {
                            Image(systemName: "mappin.circle.fill").foregroundStyle(Theme.brass)
                            VStack(alignment: .leading) {
                                Text(item.name ?? "Luogo")
                                if let t = item.placemark.title { Text(t).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                if let c = chosen {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(c.name ?? "Luogo").font(.headline)
                        HStack {
                            Button {
                                let co = c.placemark.coordinate
                                context.insert(SavedPlace(name: c.name ?? "Punto", latitude: co.latitude, longitude: co.longitude, altitude: 0))
                                message = "Punto salvato"
                            } label: { Label("Salva punto", systemImage: "mappin.and.ellipse") }
                                .buttonStyle(.bordered)
                            Button("Torna alla mia posizione") { chosen = nil }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }
                if let co = shownCoordinate {
                    CoordinateRows(lat: co.latitude, lon: co.longitude)
                    if chosen == nil, let l = sensors.location {
                        Text("Precisione ±\(Geo.number(l.horizontalAccuracy)) m. Il formato UTM e il MGRS sono quelli usati da mappe escursionistiche, soccorso e militari; il Plus Code si incolla direttamente in Google Maps.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                    }
                } else {
                    Text("In attesa del segnale GPS…")
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Formati di coordinate")
        .navigationBarTitleDisplayMode(.inline)
    }
}
