import SwiftUI
import MapKit
import SwiftData
import CoreLocation

// MARK: - Carte salvate sul dispositivo

struct MapLayerDef: Identifiable, Hashable {
    let id: String
    let name: String
    let url: String
    let credit: String
    let maxZoom: Int

    static let all: [MapLayerDef] = [
        MapLayerDef(id: "osm", name: "Stradale", url: "https://tile.openstreetmap.org/{z}/{x}/{y}.png", credit: "© OpenStreetMap contributors", maxZoom: 19),
        MapLayerDef(id: "topo", name: "Escursionistica", url: "https://tile.opentopomap.org/{z}/{x}/{y}.png", credit: "© OpenStreetMap, SRTM · © OpenTopoMap (CC-BY-SA)", maxZoom: 17)
    ]
}

enum TileStore {
    static var root: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("tiles", isDirectory: true)
    }

    static func file(_ layer: MapLayerDef, z: Int, x: Int, y: Int) -> URL {
        root.appendingPathComponent(layer.id, isDirectory: true)
            .appendingPathComponent("\(z)", isDirectory: true)
            .appendingPathComponent("\(x)", isDirectory: true)
            .appendingPathComponent("\(y).png")
    }

    static func remoteURL(_ layer: MapLayerDef, z: Int, x: Int, y: Int) -> URL? {
        URL(string: layer.url.replacingOccurrences(of: "{z}", with: "\(z)")
            .replacingOccurrences(of: "{x}", with: "\(x)")
            .replacingOccurrences(of: "{y}", with: "\(y)"))
    }

    /// Riquadro dal disco oppure da internet (e lo salva).
    static func data(_ layer: MapLayerDef, z: Int, x: Int, y: Int, network: Bool = true) async -> Data? {
        let f = file(layer, z: z, x: x, y: y)
        if let d = try? Data(contentsOf: f) { return d }
        guard network, let url = remoteURL(layer, z: z, x: x, y: y) else { return nil }
        var req = URLRequest(url: url)
        req.setValue("GeoTrek/1.0 (app personale)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 15
        guard let (d, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200, !d.isEmpty else { return nil }
        try? FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: f)
        return d
    }

    static func has(_ layer: MapLayerDef, z: Int, x: Int, y: Int) -> Bool {
        FileManager.default.fileExists(atPath: file(layer, z: z, x: x, y: y).path)
    }

    /// (x0, x1, y0, y1) dei riquadri che coprono l'area al livello z.
    static func range(south: Double, west: Double, north: Double, east: Double, z: Int) -> (Int, Int, Int, Int) {
        let n = Double(1 << z)
        func tx(_ lon: Double) -> Int { Int(floor((lon + 180) / 360 * n)) }
        func ty(_ lat: Double) -> Int {
            let r = max(-85.05, min(85.05, lat)) * .pi / 180
            return Int(floor((1 - log(tan(r) + 1 / cos(r)) / .pi) / 2 * n))
        }
        let mx = Int(n) - 1
        func c(_ v: Int) -> Int { max(0, min(mx, v)) }
        return (c(tx(west)), c(tx(east)), c(ty(north)), c(ty(south)))
    }

    static func count(south: Double, west: Double, north: Double, east: Double, zmin: Int, zmax: Int) -> Int {
        guard zmin <= zmax else { return 0 }
        var n = 0
        for z in zmin...zmax {
            let r = range(south: south, west: west, north: north, east: east, z: z)
            n += (r.1 - r.0 + 1) * (r.3 - r.2 + 1)
        }
        return n
    }

    static func sizeBytes() -> Int {
        guard let en = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total = 0
        for case let u as URL in en {
            total += (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return total
    }

    static func clear() { try? FileManager.default.removeItem(at: root) }
}

/// Carta a riquadri che usa prima il disco e poi la rete.
final class CachedTileOverlay: MKTileOverlay {
    let layer: MapLayerDef

    init(layer: MapLayerDef) {
        self.layer = layer
        super.init(urlTemplate: nil)
        canReplaceMapContent = true
        tileSize = CGSize(width: 256, height: 256)
        maximumZ = layer.maxZoom
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        let layer = self.layer
        Task {
            let d = await TileStore.data(layer, z: path.z, x: path.x, y: path.y)
            result(d, d == nil ? NSError(domain: "tiles", code: 1) : nil)
        }
    }
}

// MARK: - Mappa UIKit dentro SwiftUI

struct TileMapRepresentable: UIViewRepresentable {
    let layer: MapLayerDef
    var places: [SavedPlace]
    var tracks: [[CLLocationCoordinate2D]]
    @Binding var region: MKCoordinateRegion
    var recenter: Int
    var fitTracks: Bool
    var onLongPress: (CLLocationCoordinate2D) -> Void
    var onSelectPlace: (SavedPlace) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let v = MKMapView()
        v.delegate = context.coordinator
        v.showsUserLocation = true
        v.showsCompass = true
        v.pointOfInterestFilter = .excludingAll
        v.setRegion(region, animated: false)
        let lp = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.longPress(_:)))
        v.addGestureRecognizer(lp)
        context.coordinator.install(layer: layer, on: v)
        return v
    }

    func updateUIView(_ v: MKMapView, context: Context) {
        let c = context.coordinator
        c.parent = self
        if c.layerId != layer.id { c.install(layer: layer, on: v) }
        c.refresh(v, places: places, tracks: tracks)
        if c.recenter != recenter {
            c.recenter = recenter
            v.setRegion(region, animated: true)
        }
        if fitTracks, !c.fitted, !tracks.isEmpty {
            c.fitted = true
            var rect = MKMapRect.null
            for t in tracks { for p in t { rect = rect.union(MKMapRect(origin: MKMapPoint(p), size: MKMapSize(width: 0.1, height: 0.1))) } }
            if !rect.isNull { v.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 60, left: 40, bottom: 60, right: 40), animated: false) }
        }
        c.lastRegion = v.region
    }

    final class PlaceAnnotation: MKPointAnnotation {
        var place: SavedPlace?
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: TileMapRepresentable
        var layerId = ""
        var overlay: CachedTileOverlay?
        var recenter = 0
        var fitted = false
        var lastRegion: MKCoordinateRegion?
        var placeKey = ""
        var trackKey = ""

        init(_ p: TileMapRepresentable) { parent = p }

        func install(layer: MapLayerDef, on v: MKMapView) {
            if let o = overlay { v.removeOverlay(o) }
            let o = CachedTileOverlay(layer: layer)
            overlay = o
            layerId = layer.id
            v.insertOverlay(o, at: 0, level: .aboveLabels)
        }

        func refresh(_ v: MKMapView, places: [SavedPlace], tracks: [[CLLocationCoordinate2D]]) {
            let pk = places.map { "\($0.name)\($0.latitude)\($0.longitude)" }.joined(separator: "|")
            if pk != placeKey {
                placeKey = pk
                v.removeAnnotations(v.annotations.filter { $0 is PlaceAnnotation })
                for p in places {
                    let a = PlaceAnnotation()
                    a.coordinate = CLLocationCoordinate2D(latitude: p.latitude, longitude: p.longitude)
                    a.title = p.name
                    a.place = p
                    v.addAnnotation(a)
                }
            }
            let tk = tracks.map { "\($0.count)" }.joined(separator: ",")
            if tk != trackKey {
                trackKey = tk
                v.removeOverlays(v.overlays.filter { $0 is MKPolyline })
                for t in tracks where t.count > 1 {
                    v.addOverlay(MKPolyline(coordinates: t, count: t.count))
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let t = overlay as? MKTileOverlay { return MKTileOverlayRenderer(tileOverlay: t) }
            if let l = overlay as? MKPolyline {
                let r = MKPolylineRenderer(polyline: l)
                r.strokeColor = UIColor(red: 0.85, green: 0.26, blue: 0.18, alpha: 0.95)
                r.lineWidth = 4
                r.lineJoin = .round
                r.lineCap = .round
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is PlaceAnnotation else { return nil }
            let id = "place"
            let v = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView) ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            v.annotation = annotation
            v.markerTintColor = UIColor(red: 0.79, green: 0.64, blue: 0.29, alpha: 1)
            v.glyphImage = UIImage(systemName: "mappin")
            v.canShowCallout = true
            v.rightCalloutAccessoryView = UIButton(type: .detailDisclosure)
            return v
        }

        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
            if let a = view.annotation as? PlaceAnnotation, let p = a.place { parent.onSelectPlace(p) }
        }

        @objc func longPress(_ g: UILongPressGestureRecognizer) {
            guard g.state == .began, let v = g.view as? MKMapView else { return }
            let pt = g.location(in: v)
            parent.onLongPress(v.convert(pt, toCoordinateFrom: v))
        }
    }
}

// MARK: - Schermata Mappa

struct OfflineMapView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedPlace.date, order: .reverse) private var places: [SavedPlace]
    @Query(sort: \Track.startDate, order: .reverse) private var savedTracks: [Track]

    /// Se presente, la mappa mostra solo questo percorso e lo inquadra.
    var focusTrack: [TrackPoint]? = nil

    @AppStorage("mapLayer") private var layerId = "osm"
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 41.9, longitude: 12.5),
                                                   span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05))
    @State private var recenter = 0
    @State private var showTracks = true
    @State private var showPlaces = true
    @State private var showDownload = false
    @State private var showCache = false
    @State private var newPoint: CLLocationCoordinate2D?
    @State private var newName = ""
    @State private var target: SavedPlace?
    @State private var cacheText = ""
    @State private var visible = MKCoordinateRegion()

    private var layer: MapLayerDef { MapLayerDef.all.first { $0.id == layerId } ?? MapLayerDef.all[0] }

    private var trackCoords: [[CLLocationCoordinate2D]] {
        if let f = focusTrack { return [f.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }] }
        guard showTracks else { return [] }
        return savedTracks.map { $0.points.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) } }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TileMapRepresentable(layer: layer,
                                 places: showPlaces ? places : [],
                                 tracks: trackCoords,
                                 region: $region,
                                 recenter: recenter,
                                 fitTracks: focusTrack != nil,
                                 onLongPress: { c in newName = ""; newPoint = c },
                                 onSelectPlace: { target = $0 })
                .ignoresSafeArea(edges: .bottom)
            VStack(spacing: 10) {
                Button {
                    if let l = sensors.location {
                        region = MKCoordinateRegion(center: l.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02))
                        recenter += 1
                    }
                } label: {
                    Image(systemName: "location.fill").padding(12).background(.regularMaterial, in: Circle())
                }
            }
            .padding(.trailing, 12)
            .padding(.bottom, 34)
            VStack {
                HStack {
                    Text(layer.credit)
                        .font(.system(size: 9))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(.white.opacity(0.75))
                        .foregroundStyle(.black)
                    Spacer()
                }
                Spacer()
            }
            .padding(6)
            .allowsHitTesting(false)
        }
        .navigationTitle(focusTrack == nil ? "Mappa" : "Percorso")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Carta", selection: $layerId) {
                        ForEach(MapLayerDef.all) { l in Text("Carta \(l.name.lowercased())").tag(l.id) }
                    }
                    if focusTrack == nil {
                        Toggle("Percorsi", isOn: $showTracks)
                        Toggle("Punti salvati", isOn: $showPlaces)
                    }
                    Button { prepareDownload() } label: { Label("Salva questa zona offline…", systemImage: "arrow.down.circle") }
                    Button {
                        cacheText = String(format: "%.1f MB", Double(TileStore.sizeBytes()) / 1_048_576).replacingOccurrences(of: ".", with: ",")
                        showCache = true
                    } label: { Label("Mappe salvate…", systemImage: "internaldrive") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .onAppear {
            if let l = sensors.location {
                region = MKCoordinateRegion(center: l.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03))
                recenter += 1
            }
        }
        .sheet(isPresented: $showDownload) {
            MapDownloadSheet(layer: layer, region: visible)
                .presentationDetents([.medium])
        }
        .alert("Salva punto qui", isPresented: Binding(get: { newPoint != nil }, set: { if !$0 { newPoint = nil } })) {
            TextField("Nome", text: $newName)
            Button("Salva") {
                if let c = newPoint {
                    context.insert(SavedPlace(name: newName.isEmpty ? "Punto sulla mappa" : newName, latitude: c.latitude, longitude: c.longitude, altitude: 0))
                }
                newPoint = nil
            }
            Button("Annulla", role: .cancel) { newPoint = nil }
        } message: {
            if let c = newPoint { Text(String(format: "%.5f, %.5f", c.latitude, c.longitude)) }
        }
        .alert("Mappe salvate", isPresented: $showCache) {
            Button("Chiudi", role: .cancel) {}
            Button("Cancella tutto", role: .destructive) { TileStore.clear() }
        } message: {
            Text("Occupano \(cacheText) sul dispositivo. Le zone già viste restano disponibili anche senza rete.")
        }
        .sheet(item: $target) { p in
            NavigationStack { PlaceDetailView(place: p) }
        }
    }

    private func prepareDownload() {
        visible = region
        showDownload = true
    }
}

/// Scelta del dettaglio e scarico dell'area visibile.
struct MapDownloadSheet: View {
    let layer: MapLayerDef
    let region: MKCoordinateRegion
    @Environment(\.dismiss) private var dismiss
    @State private var zmax = 0
    @State private var running = false
    @State private var done = 0
    @State private var total = 1
    @State private var cancelled = false
    @State private var result: String?

    private var south: Double { region.center.latitude - region.span.latitudeDelta / 2 }
    private var north: Double { region.center.latitude + region.span.latitudeDelta / 2 }
    private var west: Double { region.center.longitude - region.span.longitudeDelta / 2 }
    private var east: Double { region.center.longitude + region.span.longitudeDelta / 2 }
    private var zmin: Int {
        let z = Int(round(log2(360 / max(region.span.longitudeDelta, 0.0001))))
        return max(3, min(layer.maxZoom, z))
    }
    private var count: Int { TileStore.count(south: south, west: west, north: north, east: east, zmin: zmin, zmax: max(zmax, zmin)) }
    private let cap = 2500

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Carta «\(layer.name)» dell'area che vedi ora, dal dettaglio attuale (livello \(zmin)) fino al livello \(max(zmax, zmin)).")
                        .font(.footnote)
                    Stepper("Dettaglio massimo: livello \(max(zmax, zmin))", value: $zmax, in: zmin...layer.maxZoom)
                    let mb = Double(count) * (layer.id == "topo" ? 0.03 : 0.02)
                    Text("\(count) riquadri · circa \(String(format: "%.1f", mb).replacingOccurrences(of: ".", with: ",")) MB")
                        .foregroundStyle(count > cap ? Theme.signal : .primary)
                    if count > cap {
                        Text("Zona troppo grande: avvicinare la mappa o ridurre il dettaglio (massimo 2500 riquadri per volta).")
                            .font(.caption).foregroundStyle(Theme.signal)
                    }
                    Text("Uso personale: i server delle carte accettano solo richieste contenute.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Section {
                    if running {
                        ProgressView(value: Double(done), total: Double(max(total, 1)))
                        Text("\(done) di \(total)").font(.caption)
                        Button("Interrompi", role: .destructive) { cancelled = true }
                    } else if let r = result {
                        Text(r)
                        Button("Chiudi") { dismiss() }
                    } else {
                        Button { start() } label: { Label("Scarica", systemImage: "arrow.down.circle.fill") }
                            .disabled(count > cap)
                    }
                }
            }
            .navigationTitle("Salva zona offline")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { zmax = min(layer.maxZoom, zmin + 3) }
        }
    }

    private func start() {
        running = true
        cancelled = false
        let layer = self.layer
        let (s, w, n, e, z0, z1) = (south, west, north, east, zmin, max(zmax, zmin))
        Task {
            var jobs: [(Int, Int, Int)] = []
            for z in z0...z1 {
                let r = TileStore.range(south: s, west: w, north: n, east: e, z: z)
                for x in r.0...r.1 { for y in r.2...r.3 { jobs.append((z, x, y)) } }
            }
            total = jobs.count
            var ok = 0
            for j in jobs {
                if cancelled { break }
                let had = TileStore.has(layer, z: j.0, x: j.1, y: j.2)
                if await TileStore.data(layer, z: j.0, x: j.1, y: j.2) != nil { ok += 1 }
                done += 1
                if !had { try? await Task.sleep(nanoseconds: 40_000_000) }
            }
            running = false
            result = cancelled ? "Scarico interrotto: \(ok) riquadri salvati" : "Zona salvata: \(ok) riquadri"
        }
    }
}
