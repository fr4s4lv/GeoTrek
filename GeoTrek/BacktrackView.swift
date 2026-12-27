import SwiftUI
import SwiftData
import MapKit
import CoreLocation

/// Percorso con distanze cumulate dal punto di partenza.
struct BacktrackRoute {
    var locations: [CLLocation] = []
    var cumulative: [Double] = []

    init(points: [TrackPoint]) {
        var locs: [CLLocation] = []
        var cum: [Double] = []
        locs.reserveCapacity(points.count)
        cum.reserveCapacity(points.count)
        var total = 0.0
        for (i, p) in points.enumerated() {
            let l = CLLocation(latitude: p.lat, longitude: p.lon)
            if i > 0 { total += l.distance(from: locs[i - 1]) }
            locs.append(l)
            cum.append(total)
        }
        locations = locs
        cumulative = cum
    }

    var count: Int { locations.count }
    var total: Double { cumulative.last ?? 0 }

    func nearest(to l: CLLocation, in range: ClosedRange<Int>) -> (index: Int, distance: Double) {
        var best = range.lowerBound
        var bestDistance = Double.greatestFiniteMagnitude
        for i in range {
            let d = locations[i].distance(from: l)
            if d < bestDistance {
                bestDistance = d
                best = i
            }
        }
        return (best, bestDistance)
    }
}

// MARK: - Scelta del percorso

struct BacktrackPickerView: View {
    @EnvironmentObject private var recorder: TrackRecorder
    @Query(sort: \Track.startDate, order: .reverse) private var tracks: [Track]

    var body: some View {
        List {
            Section {
                if recorder.points.count > 1 {
                    NavigationLink {
                        BacktrackGuideView(title: "Percorso in corso", points: [], live: true)
                    } label: {
                        Label("Percorso in corso: torna alla partenza", systemImage: "record.circle")
                    }
                } else {
                    Text("Avvia una registrazione dalla scheda Percorso: potrai poi tornare indietro lungo la strada fatta.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Registrazione attuale")
            }
            Section {
                ForEach(tracks) { track in
                    NavigationLink {
                        BacktrackGuideView(title: track.name, points: track.points, live: false)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.name).font(.headline)
                            Text("\(track.startDate.formatted(date: .abbreviated, time: .shortened)) – \(Geo.distanceString(track.distance))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if tracks.isEmpty {
                    Text("Nessun percorso salvato. Puoi registrarne uno o importare un file GPX dalla scheda Percorso.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Percorsi salvati")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Torna indietro")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Guida a ritroso

struct BacktrackGuideView: View {
    let title: String
    let points: [TrackPoint]
    var live: Bool = false

    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var recorder: TrackRecorder
    @State private var route = BacktrackRoute(points: [])
    @State private var index = 0
    @State private var located = false
    @State private var offRoute = 0.0

    private let lookAhead = 20.0     // metri: il bersaglio è il punto a questa distanza lungo il percorso
    private let lostDistance = 60.0

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if route.count < 2 {
                    Text("Il percorso è troppo corto per guidarti.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 30)
                } else if let l = sensors.location, located {
                    guide(l)
                    routeMap
                } else {
                    Text("In attesa del segnale GPS…")
                        .foregroundStyle(.secondary)
                        .padding(.top, 30)
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { rebuild() }
        .onChange(of: recorder.points.count) { _, _ in if live { rebuild() } }
        .onChange(of: sensors.location) { _, new in
            if let new { update(new) }
        }
    }

    // MARK: Calcolo

    private func rebuild() {
        route = BacktrackRoute(points: live ? recorder.points : points)
        if let l = sensors.location { update(l, forceGlobal: true) }
    }

    private func update(_ l: CLLocation, forceGlobal: Bool = false) {
        guard route.count >= 2 else { return }
        let last = route.count - 1
        var result: (index: Int, distance: Double)
        if located && !forceGlobal {
            let lo = max(0, index - 40)
            let hi = min(last, index + 40)
            result = route.nearest(to: l, in: lo...hi)
            if result.distance > lostDistance {
                result = route.nearest(to: l, in: 0...last)
            }
        } else {
            result = route.nearest(to: l, in: 0...last)
        }
        index = result.index
        offRoute = result.distance
        located = true
    }

    private var targetIndex: Int {
        var j = index
        while j > 0 && route.cumulative[index] - route.cumulative[j] < lookAhead { j -= 1 }
        return j
    }

    // MARK: Vista

    @ViewBuilder
    private func guide(_ l: CLLocation) -> some View {
        let remaining = route.cumulative[index] + offRoute
        let arrived = remaining < 20
        let target = offRoute > 40 ? route.locations[index] : route.locations[targetIndex]
        let bearing = Geo.bearing(from: l.coordinate, to: target.coordinate)
        let progress = route.total > 0 ? max(0, min(1, 1 - route.cumulative[index] / route.total)) : 0
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.white.opacity(0.06))
                Circle().strokeBorder(Theme.brass.opacity(0.6), lineWidth: 2)
                HandShape(length: 0.78, width: 0.14, tail: 0.1)
                    .fill(arrived ? Color.green : Theme.signal)
                    .rotationEffect(.degrees(bearing - sensors.headingUnwrapped))
                    .animation(.easeOut(duration: 0.25), value: sensors.headingUnwrapped)
                CenterCap(size: 14)
            }
            .frame(width: 200, height: 200)

            if arrived {
                Text("Sei arrivato alla partenza").font(.title2.weight(.semibold))
            } else {
                Text(Geo.distanceString(remaining))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text("da percorrere fino alla partenza").font(.footnote).foregroundStyle(.secondary)
            }
            ProgressView(value: progress).tint(Theme.brass)
            if offRoute > 40 {
                Label("Sei a \(Geo.distanceString(offRoute)) dal percorso: la freccia indica il punto più vicino.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.signal)
            }
            if let here = sensors.bestAltitude, let startAlt = (live ? recorder.points : points).first?.alt {
                let delta = startAlt - here
                Text(abs(delta) < 1 ? "La partenza è alla tua stessa quota."
                     : "La partenza è \(Geo.number(abs(delta))) m \(delta > 0 ? "più in alto" : "più in basso").")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var routeMap: some View {
        let coords = route.locations.map { $0.coordinate }
        return Map(initialPosition: .automatic) {
            UserAnnotation()
            MapPolyline(coordinates: coords).stroke(Theme.brass, lineWidth: 4)
            if let first = coords.first {
                Marker("Partenza", systemImage: "flag.fill", coordinate: first)
            }
        }
        .mapStyle(.hybrid)
        .frame(height: 260)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
