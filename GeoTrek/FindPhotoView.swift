import SwiftUI
import SwiftData
import PhotosUI
import ImageIO
import CoreLocation

/// Posizione ricavata da una foto (dati EXIF) o da un link di Google Maps.
struct FoundPoint {
    var coordinate: CLLocationCoordinate2D
    var altitude: Double?
    var date: Date?
    var thumbnail: UIImage?
    var source: String
}

enum PointReader {
    // MARK: Foto

    static func fromPhoto(_ data: Data) -> FoundPoint? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
              var lat = gps[kCGImagePropertyGPSLatitude] as? Double,
              var lon = gps[kCGImagePropertyGPSLongitude] as? Double else { return nil }
        if (gps[kCGImagePropertyGPSLatitudeRef] as? String) == "S" { lat = -lat }
        if (gps[kCGImagePropertyGPSLongitudeRef] as? String) == "W" { lon = -lon }
        var alt = gps[kCGImagePropertyGPSAltitude] as? Double
        if let a = alt, (gps[kCGImagePropertyGPSAltitudeRef] as? Int) == 1 { alt = -a }

        var date: Date?
        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy:MM:dd HH:mm:ss"
            date = f.date(from: text)
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 700
        ]
        var thumb: UIImage?
        if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) {
            thumb = UIImage(cgImage: cg)
        }
        guard abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        return FoundPoint(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                          altitude: alt, date: date, thumbnail: thumb, source: "foto")
    }

    // MARK: Testo e link

    private static func number(_ s: Substring) -> Double? { Double(s) }

    /// Cerca coordinate in un testo: «45.46, 9.19», link di Google Maps con @lat,lon, q=lat,lon, !3d…!4d…
    static func coordinate(in text: String) -> CLLocationCoordinate2D? {
        let decoded = text.removingPercentEncoding ?? text
        let patterns = [
            "@(-?\\d{1,3}\\.\\d+),(-?\\d{1,3}\\.\\d+)",
            "!3d(-?\\d{1,3}\\.\\d+)!4d(-?\\d{1,3}\\.\\d+)",
            "[?&](?:q|ll|query|destination|center|daddr)=(-?\\d{1,3}\\.\\d+)[, ]\\s*(-?\\d{1,3}\\.\\d+)",
            "^\\s*(-?\\d{1,3}\\.\\d+)\\s*[,;]?\\s+(-?\\d{1,3}\\.\\d+)\\s*$",
            "^\\s*(-?\\d{1,3}\\.\\d+)\\s*,\\s*(-?\\d{1,3}\\.\\d+)\\s*$"
        ]
        for p in patterns {
            guard let re = try? NSRegularExpression(pattern: p) else { continue }
            let ns = decoded as NSString
            if let m = re.firstMatch(in: decoded, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges == 3,
               let la = Double(ns.substring(with: m.range(at: 1))),
               let lo = Double(ns.substring(with: m.range(at: 2))),
               abs(la) <= 90, abs(lo) <= 180 {
                return CLLocationCoordinate2D(latitude: la, longitude: lo)
            }
        }
        return nil
    }

    /// Come `coordinate(in:)`, ma se è un link breve di Google Maps lo apre per leggere l'indirizzo finale.
    static func resolve(_ text: String) async -> FoundPoint? {
        if let c = coordinate(in: text) {
            return FoundPoint(coordinate: c, altitude: nil, date: nil, thumbnail: nil, source: "coordinate")
        }
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "http" || url.scheme == "https" else { return nil }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        guard let (data, resp) = try? await URLSession.shared.data(for: req) else { return nil }
        if let final = resp.url?.absoluteString, let c = coordinate(in: final) {
            return FoundPoint(coordinate: c, altitude: nil, date: nil, thumbnail: nil, source: "link")
        }
        let body = String(decoding: data.prefix(400_000), as: UTF8.self)
        if let c = coordinate(in: body) {
            return FoundPoint(coordinate: c, altitude: nil, date: nil, thumbnail: nil, source: "link")
        }
        return nil
    }
}

// MARK: - Schermata

struct FindPhotoView: View {
    @Environment(\.modelContext) private var context
    @State private var pickerItem: PhotosPickerItem?
    @State private var found: FoundPoint?
    @State private var name = ""
    @State private var message: String?
    @State private var loading = false
    @State private var linkText = ""
    @State private var saved: SavedPlace?

    var body: some View {
        List {
            Section {
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    Label("Scegli una foto dalla galleria", systemImage: "photo.on.rectangle")
                        .font(.headline)
                }
            } footer: {
                Text("Se la foto ha la posizione (tutte quelle scattate con il GPS attivo), puoi tornare dove è stata scattata. Nel selettore, tocca «Opzioni» e lascia attiva «Posizione», altrimenti iOS la nasconde.")
            }

            Section {
                TextField("Link di Google Maps o coordinate", text: $linkText, axis: .vertical)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .lineLimit(1...3)
                Button {
                    Task { await readLink() }
                } label: {
                    Label("Leggi il link", systemImage: "link")
                }
                .disabled(linkText.trimmingCharacters(in: .whitespaces).isEmpty || loading)
            } header: {
                Text("Da Google Maps")
            } footer: {
                Text("In Google Maps tocca un luogo, poi Condividi › Copia il link e incollalo qui. Vanno bene anche coordinate come «45.4642, 9.1900».")
            }

            if loading {
                Section { HStack { ProgressView(); Text("Lettura in corso…").foregroundStyle(.secondary) } }
            }
            if let message {
                Section { Text(message).foregroundStyle(Theme.signal) }
            }
            if let f = found {
                Section("Posizione trovata (\(f.source))") {
                    if let img = f.thumbnail {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    Text("\(Geo.number(f.coordinate.latitude, 5))°, \(Geo.number(f.coordinate.longitude, 5))°")
                        .font(.headline).monospacedDigit()
                    if let a = f.altitude { Text("Quota \(Geo.number(a)) m").font(.subheadline).foregroundStyle(.secondary) }
                    if let d = f.date {
                        Text("Scattata il \(d.formatted(date: .long, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                    }
                    TextField("Nome del punto", text: $name)
                    Button {
                        save(f)
                    } label: {
                        Label("Salva e guidami fin lì", systemImage: "location.north.circle.fill").font(.headline)
                    }
                    .tint(Theme.brass)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Da foto o link")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickerItem) { _, item in
            Task { await loadPhoto(item) }
        }
        .navigationDestination(item: $saved) { place in
            PlaceDetailView(place: place)
        }
    }

    @MainActor
    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        loading = true
        message = nil
        found = nil
        defer { loading = false }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            message = "Non sono riuscito a leggere la foto."
            return
        }
        if let f = PointReader.fromPhoto(data) {
            found = f
            name = "Foto del " + (f.date ?? Date()).formatted(date: .abbreviated, time: .omitted)
        } else {
            message = "Questa foto non contiene la posizione. Nel selettore tocca «Opzioni» e attiva «Posizione», oppure scegli una foto scattata con il GPS attivo."
        }
    }

    @MainActor
    private func readLink() async {
        loading = true
        message = nil
        found = nil
        defer { loading = false }
        if let f = await PointReader.resolve(linkText) {
            found = f
            name = "Punto da Google Maps"
        } else {
            message = "Non ho trovato le coordinate. Prova a incollare il link lungo del luogo oppure le coordinate."
        }
    }

    private func save(_ f: FoundPoint) {
        let title = name.trimmingCharacters(in: .whitespaces).isEmpty ? "Punto da foto" : name
        var note = ""
        if let d = f.date { note = "Foto scattata il " + d.formatted(date: .long, time: .shortened) }
        let place = SavedPlace(name: title, note: note,
                               latitude: f.coordinate.latitude, longitude: f.coordinate.longitude,
                               altitude: f.altitude ?? 0)
        context.insert(place)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        saved = place
    }
}
