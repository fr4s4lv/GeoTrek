import SwiftUI
import SwiftData
import CoreLocation

/// Rotta: si sceglie una direzione (in gradi) o un punto salvato e la bussola dice di quanto girare.
struct RouteView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Query(sort: \SavedPlace.date, order: .reverse) private var places: [SavedPlace]
    @AppStorage("routeAzimuth") private var stored: Double = -1
    @State private var place: SavedPlace?
    @State private var showAsk = false
    @State private var showPlaces = false
    @State private var text = ""
    @State private var onCourse = false

    private var target: Double? {
        if let p = place, let l = sensors.location {
            return Geo.bearing(from: l.coordinate, to: CLLocationCoordinate2D(latitude: p.latitude, longitude: p.longitude))
        }
        return stored >= 0 ? stored : nil
    }

    private var diff: Double? {
        guard let t = target, sensors.hasHeading else { return nil }
        return Astro.wrap180(t - sensors.heading)
    }

    private var guide: String {
        guard sensors.hasHeading else { return "Sensore non disponibile" }
        guard target != nil else { return "Scegliere una direzione o un punto" }
        guard let d = diff else { return "Cerco la direzione…" }
        if abs(d) <= 5 { return "Sei sulla rotta" }
        return d > 0 ? "Gira a destra di \(Int(d.rounded()))°" : "Gira a sinistra di \(Int((-d).rounded()))°"
    }

    var body: some View {
        let on = diff.map { abs($0) <= 5 } ?? false
        ScrollView {
            VStack(spacing: 14) {
                ZStack {
                    CompassView(style: .classic, heading: sensors.headingUnwrapped)
                    if let t = target {
                        TargetArrow(angle: t - sensors.headingUnwrapped, on: on)
                    }
                }
                .frame(maxWidth: 420)
                .aspectRatio(1, contentMode: .fit)
                Text(sensors.hasHeading ? "\(Int(sensors.heading.rounded()) % 360)° \(Geo.cardinal(sensors.heading))" : "–")
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                Text(guide)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(on ? Theme.teal : Theme.brass)
                if let t = target {
                    if let p = place, let l = sensors.location {
                        let d = l.distance(from: CLLocation(latitude: p.latitude, longitude: p.longitude))
                        Text("\(p.name): rotta \(Int(t.rounded()))° \(Geo.cardinal(t)) · \(Geo.distanceString(d))")
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Rotta \(Int(t.rounded()))° \(Geo.cardinal(t))").foregroundStyle(.secondary)
                    }
                }
                let decl = sensors.declination.map { (sensors.useTrueNorth ? "Nord geografico" : "Nord magnetico") + " · declinazione " + ($0 >= 0 ? "+" : "−") + Geo.number(abs($0), 1) + "°" }
                    ?? (sensors.useTrueNorth ? "Nord geografico" : "Nord magnetico")
                Text(decl).font(.caption).foregroundStyle(.secondary)
                Toggle("Usa il nord geografico", isOn: $sensors.useTrueNorth).card()
                HStack {
                    Button { text = stored >= 0 ? "\(Int(stored))" : ""; showAsk = true } label: { Label("Gradi…", systemImage: "pencil") }
                        .buttonStyle(.borderedProminent)
                    Button { place = nil; stored = sensors.heading } label: { Label("Direzione attuale", systemImage: "flag.fill") }
                        .buttonStyle(.bordered)
                        .disabled(!sensors.hasHeading)
                }
                HStack {
                    Button { showPlaces = true } label: { Label("Verso un punto", systemImage: "mappin") }
                        .buttonStyle(.bordered)
                    if target != nil {
                        Button(role: .destructive) { place = nil; stored = -1 } label: { Label("Togli", systemImage: "xmark") }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Rotta")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: on) { _, now in
            if now { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        }
        .alert("Direzione da seguire", isPresented: $showAsk) {
            TextField("Gradi (0–360)", text: $text).keyboardType(.decimalPad)
            Button("Imposta") {
                if let v = Double(text.replacingOccurrences(of: ",", with: ".")) {
                    place = nil
                    stored = Geo.normalized(v)
                }
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("0 = nord, 90 = est, 180 = sud, 270 = ovest")
        }
        .sheet(isPresented: $showPlaces) {
            NavigationStack {
                List {
                    if places.isEmpty { Text("Nessun punto salvato").foregroundStyle(.secondary) }
                    ForEach(places) { p in
                        Button {
                            place = p
                            showPlaces = false
                        } label: {
                            HStack {
                                Image(systemName: "mappin.circle.fill").foregroundStyle(Theme.brass)
                                Text(p.name)
                                Spacer()
                                if let l = sensors.location {
                                    Text(Geo.distanceString(l.distance(from: CLLocation(latitude: p.latitude, longitude: p.longitude))))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Verso un punto")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { showPlaces = false } } }
            }
        }
    }
}

/// Freccia sul bordo dello strumento, verso la rotta scelta (0° = in alto).
private struct TargetArrow: View {
    let angle: Double
    let on: Bool

    var body: some View {
        GeometryReader { g in
            let r = min(g.size.width, g.size.height) / 2
            let col = on ? Theme.teal : Color(red: 1, green: 0.69, blue: 0.13)
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: r, y: r - r * 0.18))
                    p.addLine(to: CGPoint(x: r, y: r - r * 0.72))
                }
                .stroke(col.opacity(0.85), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Path { p in
                    p.move(to: CGPoint(x: r, y: 0))
                    p.addLine(to: CGPoint(x: r - r * 0.075, y: r * 0.18))
                    p.addLine(to: CGPoint(x: r + r * 0.075, y: r * 0.18))
                    p.closeSubpath()
                }
                .fill(col)
            }
            .frame(width: r * 2, height: r * 2)
            .rotationEffect(.degrees(angle))
            .frame(width: g.size.width, height: g.size.height)
        }
        .allowsHitTesting(false)
    }
}
