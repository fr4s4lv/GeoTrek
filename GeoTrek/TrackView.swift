import SwiftUI
import SwiftData
import MapKit
import Charts
import UniformTypeIdentifiers

private func coordinates(_ points: [TrackPoint]) -> [CLLocationCoordinate2D] {
    points.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
}

private func clock(_ seconds: Double) -> String {
    let t = Int(seconds)
    return String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
}

private func km(_ meters: Double) -> String {
    meters < 1000 ? "\(Int(meters.rounded())) m" : "\(Geo.number(meters / 1000, 2)) km"
}

struct TrackView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var recorder: TrackRecorder
    @Environment(\.modelContext) private var context
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showSaved = false
    @State private var askName = false
    @State private var name = ""
    @AppStorage("backgroundTracking") private var background = true

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $camera) {
                    UserAnnotation()
                    if recorder.points.count > 1 {
                        MapPolyline(coordinates: coordinates(recorder.points))
                            .stroke(Theme.brass, lineWidth: 5)
                    }
                    if let first = recorder.points.first {
                        Marker("Partenza", systemImage: "flag.fill",
                               coordinate: CLLocationCoordinate2D(latitude: first.lat, longitude: first.lon))
                    }
                }
                .mapStyle(.hybrid(elevation: .realistic))
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                    MapScaleView()
                }

                panel
                    .padding()
            }
            .navigationTitle("Percorso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSaved = true } label: {
                        Label("Percorsi salvati", systemImage: "list.bullet")
                    }
                }
            }
            .sheet(isPresented: $showSaved) { SavedTracksView() }
            .alert("Salva percorso", isPresented: $askName) {
                TextField("Nome", text: $name)
                Button("Salva") { save() }
                Button("Scarta", role: .destructive) { recorder.reset() }
                Button("Continua a registrare", role: .cancel) { recorder.start() }
            } message: {
                Text("Dai un nome al percorso per ritrovarlo nell'elenco.")
            }
        }
    }

    private var panel: some View {
        VStack(spacing: 12) {
            HStack {
                stat("Distanza", km(recorder.distance))
                Spacer()
                stat("Tempo", clock(recorder.elapsed))
                Spacer()
                stat("Salita", "\(Int(recorder.ascent.rounded())) m")
                Spacer()
                stat("Velocità", "\(Geo.number(sensors.speed * 3.6, 1)) km/h")
            }
            HStack(spacing: 12) {
                switch recorder.state {
                case .idle:
                    Button { recorder.start() } label: {
                        Label("Avvia", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                case .recording:
                    Button { recorder.pause() } label: {
                        Label("Pausa", systemImage: "pause.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    finishButton
                case .paused:
                    Button { recorder.start() } label: {
                        Label("Riprendi", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    finishButton
                }
            }
            .controlSize(.large)
            .tint(Theme.brass)
            if recorder.state == .idle {
                Toggle("Continua anche a schermo spento", isOn: $background)
                    .font(.caption)
                    .tint(Theme.brass)
            }
            if recorder.state == .recording && background {
                Text("Registrazione in corso: continua anche con lo schermo spento.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var finishButton: some View {
        Button {
            recorder.pause()
            name = "Percorso del " + Date.now.formatted(date: .abbreviated, time: .shortened)
            askName = true
        } label: {
            Label("Fine", systemImage: "stop.fill").frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit())
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let track = recorder.finish(name: trimmed.isEmpty ? "Percorso senza nome" : trimmed) {
            context.insert(track)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}

// MARK: - Percorsi salvati

struct SavedTracksView: View {
    @Query(sort: \Track.startDate, order: .reverse) private var tracks: [Track]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var showImporter = false
    @State private var importMessage: String?

    var body: some View {
        NavigationStack {
            List {
                ForEach(tracks) { track in
                    NavigationLink {
                        TrackDetailView(track: track)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.name).font(.headline)
                            Text("\(track.startDate.formatted(date: .abbreviated, time: .shortened)) – \(km(track.distance)) – \(clock(track.duration))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(tracks[index]) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .overlay {
                if tracks.isEmpty {
                    ContentUnavailableView("Nessun percorso salvato",
                                           systemImage: "figure.hiking",
                                           description: Text("Registra un percorso dalla schermata Percorso e toccando Fine lo trovi qui."))
                }
            }
            .navigationTitle("Percorsi salvati")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .secondaryAction) {
                    Button { showImporter = true } label: {
                        Label("Importa GPX, KML o GeoJSON", systemImage: "square.and.arrow.down")
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } }
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [UTType.gpxFile, UTType.xml, UTType.data],
                          allowsMultipleSelection: true) { result in
                importFiles(result)
            }
            .alert("Importazione", isPresented: Binding(get: { importMessage != nil },
                                                        set: { if !$0 { importMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importMessage ?? "")
            }
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else {
            importMessage = "Non sono riuscito ad aprire il file."
            return
        }
        var added = 0
        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { continue }
            let base = url.deletingPathExtension().lastPathComponent
            if let track = GPX.parse(data, fallbackName: base) {
                context.insert(track)
                added += 1
            }
        }
        if added > 0 {
            importMessage = added == 1 ? "Percorso importato." : "\(added) percorsi importati."
        } else {
            importMessage = "Nel file non ho trovato nessun percorso valido (formati letti: GPX, KML, GeoJSON). I file KMZ vanno esportati come KML."
        }
    }
}

struct TrackDetailView: View {
    @Bindable var track: Track

    private struct ProfilePoint: Identifiable {
        let id: Int
        let distanceKm: Double
        let altitude: Double
    }

    private var profile: [ProfilePoint] {
        let pts = track.points
        var out: [ProfilePoint] = []
        var dist = 0.0
        for (i, p) in pts.enumerated() {
            if i > 0 {
                let a = CLLocation(latitude: pts[i - 1].lat, longitude: pts[i - 1].lon)
                let b = CLLocation(latitude: p.lat, longitude: p.lon)
                dist += b.distance(from: a)
            }
            out.append(ProfilePoint(id: i, distanceKm: dist / 1000, altitude: p.alt))
        }
        return out
    }

    var body: some View {
        let pts = track.points
        let prof = profile
        return Form {
            Section {
                Map(initialPosition: .automatic) {
                    MapPolyline(coordinates: coordinates(pts)).stroke(Theme.brass, lineWidth: 5)
                    if let f = pts.first {
                        Marker("Partenza", systemImage: "flag.fill", coordinate: CLLocationCoordinate2D(latitude: f.lat, longitude: f.lon))
                    }
                    if let l = pts.last, pts.count > 1 {
                        Marker("Arrivo", systemImage: "flag.checkered", coordinate: CLLocationCoordinate2D(latitude: l.lat, longitude: l.lon))
                    }
                }
                .mapStyle(.hybrid)
                .frame(height: 260)
                .listRowInsets(EdgeInsets())
            }

            Section("Nome") {
                TextField("Nome", text: $track.name)
            }

            Section {
                NavigationLink {
                    BacktrackGuideView(title: track.name, points: pts)
                } label: {
                    Label("Segui il percorso a ritroso", systemImage: "arrow.uturn.backward.circle")
                }
            }

            Section {
                NavigationLink {
                    OfflineMapView(focusTrack: pts)
                } label: {
                    Label("Apri sulla mappa (anche offline)", systemImage: "map")
                }
            }

            Section("Statistiche") {
                LabeledContent("Distanza", value: km(track.distance))
                LabeledContent("Durata", value: clock(track.duration))
                LabeledContent("Salita", value: "\(Int(track.ascent.rounded())) m")
                LabeledContent("Discesa", value: "\(Int(track.descent.rounded())) m")
                LabeledContent("Velocità massima", value: "\(Geo.number(track.maxSpeed * 3.6, 1)) km/h")
                if track.duration > 0 {
                    LabeledContent("Velocità media", value: "\(Geo.number(track.distance / track.duration * 3.6, 1)) km/h")
                }
                if let lo = pts.map(\.alt).min(), let hi = pts.map(\.alt).max() {
                    LabeledContent("Quota minima / massima", value: "\(Int(lo.rounded())) m / \(Int(hi.rounded())) m")
                }
                LabeledContent("Tempo stimato (Naismith)", value: clock((track.distance / 5000 + track.ascent / 600) * 3600))
            }

            if prof.count > 2 {
                Section("Profilo altimetrico (m)") {
                    Chart(prof) { p in
                        AreaMark(x: .value("km", p.distanceKm), y: .value("m", p.altitude))
                            .foregroundStyle(Theme.brass.opacity(0.25))
                        LineMark(x: .value("km", p.distanceKm), y: .value("m", p.altitude))
                            .foregroundStyle(Theme.brass)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 160)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(track.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: GPX.document(for: track), preview: SharePreview(track.name)) {
                    Label("Esporta GPX", systemImage: "square.and.arrow.up")
                }
            }
        }
    }
}
