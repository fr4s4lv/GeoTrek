import SwiftUI

// MARK: - Geometria e opzioni

enum AstrolabeMode: Int {
    case classic = 0     // astrolabio tradizionale: bordo al Tropico del Capricorno
    case full = 1        // tutto il cielo, fino al polo sud celeste
}

struct AstrolabeGeometry {
    var size: CGSize
    var zoom: CGFloat
    var pan: CGSize
    var mode: AstrolabeMode
    var lat: Double
    var lon: Double
    var date: Date

    var center: CGPoint { CGPoint(x: size.width / 2 + pan.width, y: size.height / 2 + pan.height) }
    var radius: CGFloat { min(size.width, size.height) / 2 * 0.90 * zoom }
    var jd: Double { Astro.julianDate(date) }
    var lst: Double { Astro.gmst(jd) + lon }

    private var capRadius: Double { tan((90 + 23.44) / 2 * Astro.rad) }

    /// Distanza dal centro (0…1) per una declinazione.
    func radial(_ declination: Double) -> Double {
        let dec = max(declination, -89)
        switch mode {
        case .classic: return tan((90 - dec) / 2 * Astro.rad) / capRadius
        case .full: return (90 - dec) / 180
        }
    }

    func point(dec: Double, angle: Double) -> CGPoint {
        let r = radial(dec)
        let a = angle * Astro.rad
        return CGPoint(x: center.x + radius * CGFloat(r * sin(a)),
                       y: center.y - radius * CGFloat(r * cos(a)))
    }

    /// Posizione sulla rete (che ruota con il tempo siderale).
    func rete(ra: Double, dec: Double) -> CGPoint { point(dec: dec, angle: lst - ra) }
}

struct AstrolabeOptions {
    var constellations = true
    var constellationLabels = true
    var starNames = true
    var faintStars = true          // stelle del catalogo esteso
    var asterisms = false
    var artMode: ArtMode = .off
    var milkyWay = false
    var fullscreen = false
    var targetID = "sun"
    var selectedKey: String? = nil
}

struct SkyPick: Identifiable, Equatable {
    enum Kind { case star, constellation, sun, moon, planet }
    let kind: Kind
    let key: String
    var id: String { "\(kind)-\(key)" }
}

// MARK: - Disegno

enum AstrolabeRenderer {
    static func draw(_ ctx: GraphicsContext, geo: AstrolabeGeometry, opt: AstrolabeOptions) {
        let rad = Astro.rad
        let c = geo.center
        let radius = geo.radius
        let lat = geo.lat
        let zoom = Double(geo.zoom)
        let screen = CGRect(origin: .zero, size: geo.size).insetBy(dx: -40, dy: -40)

        func curve(_ pts: [CGPoint]) -> Path {
            var p = Path()
            for (i, q) in pts.enumerated() {
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            return p
        }
        func circle(_ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        }
        func radiusAt(_ dec: Double) -> CGFloat { radius * CGFloat(geo.radial(dec)) }
        func altCircle(_ alt: Double) -> Path {
            var pts: [CGPoint] = []
            for az in stride(from: 0.0, through: 360.0, by: 3.0) {
                let e = Astro.equatorialFromHorizontal(alt: alt, az: az, lat: lat)
                pts.append(geo.point(dec: e.dec, angle: e.hourAngle))
            }
            return curve(pts)
        }
        func azLine(_ az: Double) -> Path {
            var pts: [CGPoint] = []
            for alt in stride(from: 0.0, through: 90.0, by: 3.0) {
                let e = Astro.equatorialFromHorizontal(alt: alt, az: az, lat: lat)
                pts.append(geo.point(dec: e.dec, angle: e.hourAngle))
            }
            return curve(pts)
        }
        func insideDisk(_ p: CGPoint) -> Bool {
            hypot(p.x - c.x, p.y - c.y) <= radius
        }

        let g = ctx
        let face = circle(radius)
        g.fill(face, with: .radialGradient(Gradient(colors: [Color(red: 0.12, green: 0.17, blue: 0.16), Color(red: 0.06, green: 0.09, blue: 0.08)]),
                                           center: c, startRadius: 0, endRadius: radius))

        var inner = g
        inner.clip(to: face)

        // --- timpano: dipende dal luogo ---
        let line = Color.white
        inner.stroke(circle(radiusAt(0)), with: .color(line.opacity(0.30)), lineWidth: 1.2)        // equatore
        inner.stroke(circle(radiusAt(23.44)), with: .color(line.opacity(0.22)), lineWidth: 0.8)    // Tropico del Cancro
        if geo.mode == .full {
            inner.stroke(circle(radiusAt(-23.44)), with: .color(line.opacity(0.22)), lineWidth: 0.8)
        }
        for az in stride(from: 0.0, to: 360.0, by: 30.0) {
            inner.stroke(azLine(az), with: .color(line.opacity(0.10)), lineWidth: 0.7)
        }
        for alt in stride(from: 10.0, through: 80.0, by: 10.0) {
            inner.stroke(altCircle(alt), with: .color(line.opacity(0.20)), lineWidth: 0.8)
        }
        for alt in [-6.0, -12.0, -18.0] {
            inner.stroke(altCircle(alt), with: .color(Color(red: 0.45, green: 0.6, blue: 1.0).opacity(0.35)),
                         style: StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
        }
        inner.stroke(altCircle(0), with: .color(Color.white.opacity(0.85)), lineWidth: 2)   // orizzonte

        var meridian = Path()
        meridian.move(to: CGPoint(x: c.x, y: c.y - radius))
        meridian.addLine(to: CGPoint(x: c.x, y: c.y + radius))
        inner.stroke(meridian, with: .color(line.opacity(0.35)), lineWidth: 1)

        // zenit
        let z = geo.point(dec: lat, angle: 0)
        inner.fill(Path(ellipseIn: CGRect(x: z.x - 3, y: z.y - 3, width: 6, height: 6)), with: .color(Color.white))
        inner.draw(Text("Z").font(.system(size: 10, weight: .bold)).foregroundColor(.white),
                   at: CGPoint(x: z.x + 8, y: z.y), anchor: .leading)

        // est e ovest sull'orizzonte
        for (label, az) in [("E", 90.0), ("O", 270.0)] {
            let e = Astro.equatorialFromHorizontal(alt: 0, az: az, lat: lat)
            let p = geo.point(dec: e.dec, angle: e.hourAngle)
            inner.draw(Text(label).font(.system(size: 12, weight: .bold)).foregroundColor(.white),
                       at: CGPoint(x: p.x + (az < 180 ? -12 : 12), y: p.y), anchor: .center)
        }

        // --- rete: ruota con il tempo ---
        let jd = geo.jd

        // eclittica
        var eclipticPoints: [CGPoint] = []
        for lam in stride(from: 0.0, through: 360.0, by: 2.0) {
            let e = Astro.eclipticPoint(lam)
            eclipticPoints.append(geo.rete(ra: e.ra, dec: e.dec))
        }
        inner.stroke(curve(eclipticPoints), with: .color(Theme.brass.opacity(0.9)), lineWidth: 1.8)
        let zodiac = ["Ari", "Tau", "Gem", "Cnc", "Leo", "Vir", "Lib", "Sco", "Sgr", "Cap", "Aqr", "Psc"]
        for (i, name) in zodiac.enumerated() {
            let start = Astro.eclipticPoint(Double(i) * 30)
            let mid = Astro.eclipticPoint(Double(i) * 30 + 15)
            let ps = geo.rete(ra: start.ra, dec: start.dec)
            let pm = geo.rete(ra: mid.ra, dec: mid.dec)
            inner.fill(Path(ellipseIn: CGRect(x: ps.x - 2, y: ps.y - 2, width: 4, height: 4)), with: .color(Theme.brass))
            if !opt.constellationLabels {
                inner.draw(Text(name).font(.system(size: 8, weight: .medium)).foregroundColor(Theme.brass.opacity(0.9)), at: pm, anchor: .center)
            }
        }

        // Via Lattea sfumata
        let sky = SkyDataStore.snapshot
        if opt.milkyWay && !sky.milkyWay.isEmpty {
            MilkyWayRenderer.draw(inner, rings: sky.milkyWay, blur: min(10, max(3, CGFloat(zoom) * 3)),
                                  boost: zoom >= 2 ? 1.25 : 1.0) { ra, dec in
                let pos = Astro.starPosition(ra: ra, dec: dec, jd: jd)
                return geo.rete(ra: pos.ra, dec: pos.dec)
            }
        }

        // immagini delle costellazioni (tavole in stile atlante)
        ConstellationArt.draw(inner, in: screen, opacity: opt.fullscreen ? 0.45 : 0.32, mode: opt.artMode) { ra, dec in
            let pos = Astro.starPosition(ra: ra, dec: dec, jd: jd)
            return geo.rete(ra: pos.ra, dec: pos.dec)
        }

        // figure delle costellazioni
        if opt.constellations {
            let figureColor = Color(red: 0.45, green: 0.65, blue: 0.95).opacity(0.5)
            if !sky.constellationLines.isEmpty {
                var path = Path()
                for poly in sky.constellationLines {
                    for (i, q) in poly.enumerated() {
                        let pos = Astro.starPosition(ra: q.ra, dec: q.dec, jd: jd)
                        let p = geo.rete(ra: pos.ra, dec: pos.dec)
                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                }
                inner.stroke(path, with: .color(figureColor), lineWidth: 1)
            } else {
                for polylines in ConstellationFigures.lines.values {
                    for poly in polylines {
                        var path = Path()
                        var started = false
                        for id in poly {
                            guard let s = StarCatalog.byID[id] else { continue }
                            let pos = Astro.starPosition(ra: s.ra, dec: s.dec, jd: jd)
                            let p = geo.rete(ra: pos.ra, dec: pos.dec)
                            if started { path.addLine(to: p) } else { path.move(to: p); started = true }
                        }
                        inner.stroke(path, with: .color(figureColor), lineWidth: 1)
                    }
                }
            }
        }

        // asterismi (disegni popolari: Grande Carro, Triangolo estivo…)
        if opt.asterisms {
            let astColor = Color(red: 0.98, green: 0.72, blue: 0.38)
            let dash = StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [5, 3])
            let showLabel = zoom >= (opt.fullscreen ? 2.5 : 3)
            if !sky.asterisms.isEmpty {
                for a in sky.asterisms {
                    var path = Path()
                    var first: CGPoint?
                    for poly in a.lines {
                        for (i, q) in poly.enumerated() {
                            let pos = Astro.starPosition(ra: q.ra, dec: q.dec, jd: jd)
                            let p = geo.rete(ra: pos.ra, dec: pos.dec)
                            if first == nil { first = p }
                            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                        }
                    }
                    inner.stroke(path, with: .color(astColor.opacity(0.6)), style: dash)
                    if showLabel && !a.name.isEmpty {
                        var at = first
                        if let l = a.label {
                            let pos = Astro.starPosition(ra: l.ra, dec: l.dec, jd: jd)
                            at = geo.rete(ra: pos.ra, dec: pos.dec)
                        }
                        if let at, screen.contains(at), insideDisk(at) {
                            inner.draw(Text(AsterismNames.italian(a.name)).font(.system(size: 9, weight: .medium).italic())
                                            .foregroundColor(astColor.opacity(0.9)),
                                       at: at, anchor: .center)
                        }
                    }
                }
            } else {
                for a in BuiltInAsterisms.all {
                    var path = Path()
                    var anchorPoints: [CGPoint] = []
                    for ids in a.lines {
                        var started = false
                        for id in ids {
                            guard let s = StarCatalog.byID[id] else { continue }
                            let pos = Astro.starPosition(ra: s.ra, dec: s.dec, jd: jd)
                            let p = geo.rete(ra: pos.ra, dec: pos.dec)
                            anchorPoints.append(p)
                            if started { path.addLine(to: p) } else { path.move(to: p); started = true }
                        }
                    }
                    inner.stroke(path, with: .color(astColor.opacity(0.6)), style: dash)
                    if showLabel, !anchorPoints.isEmpty {
                        let mx = anchorPoints.map(\.x).reduce(0, +) / CGFloat(anchorPoints.count)
                        let my = anchorPoints.map(\.y).reduce(0, +) / CGFloat(anchorPoints.count)
                        let at = CGPoint(x: mx, y: my + 10)
                        if screen.contains(at), insideDisk(at) {
                            inner.draw(Text(a.name).font(.system(size: 9, weight: .medium).italic())
                                            .foregroundColor(astColor.opacity(0.9)),
                                       at: at, anchor: .center)
                        }
                    }
                }
            }
        }

        // stelle
        let sizeFactor = CGFloat(min(2.0, 0.85 + 0.15 * zoom))
        var labelLimit = (opt.fullscreen ? 2.2 : 1.7) + 1.4 * log2(max(zoom, 1))
        if zoom >= 6 { labelLimit = 99 }
        if opt.faintStars && !sky.stars.isEmpty {
            let magLimit = min(6.6, (opt.fullscreen ? 4.4 : 3.6) + 1.4 * log2(max(zoom, 1)))
            let palette: [Color] = [Color(red: 0.72, green: 0.82, blue: 1.0), Color(red: 1.0, green: 0.98, blue: 0.94),
                                    Color(red: 1.0, green: 0.90, blue: 0.62), Color(red: 1.0, green: 0.75, blue: 0.50)]
            var buckets: [Int: Path] = [:]
            for st in sky.stars {
                if st.mag > magLimit { break }
                let pos = Astro.starPosition(ra: st.ra, dec: st.dec, jd: jd)
                let p = geo.rete(ra: pos.ra, dec: pos.dec)
                guard screen.contains(p), insideDisk(p) else { continue }
                let d = CGFloat(max(1.0, 5.0 - 0.72 * st.mag)) * sizeFactor
                let colorIndex = st.bv < 0.25 ? 0 : (st.bv < 0.8 ? 1 : (st.bv < 1.2 ? 2 : 3))
                let key = Int((d * 2).rounded()) * 4 + colorIndex
                var path = buckets[key] ?? Path()
                path.addEllipse(in: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
                buckets[key] = path
            }
            for (key, path) in buckets {
                inner.fill(path, with: .color(palette[key % 4]))
            }
        }
        for s in StarCatalog.all {
            let pos = Astro.starPosition(ra: s.ra, dec: s.dec, jd: jd)
            let p = geo.rete(ra: pos.ra, dec: pos.dec)
            guard screen.contains(p), insideDisk(p) else { continue }
            let d = CGFloat(max(1.8, 4.6 - 1.0 * (s.mag + 1.5))) * sizeFactor
            inner.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)),
                       with: .color(Color(red: 1.0, green: 0.97, blue: 0.85)))
            let special = s.id == opt.targetID || s.id == opt.selectedKey
            if opt.starNames && (s.mag <= labelLimit || special) {
                inner.draw(Text(s.name).font(.system(size: opt.fullscreen ? 9 : 8, weight: special ? .bold : .regular))
                                .foregroundColor(Color.white.opacity(special ? 1 : 0.75)),
                           at: CGPoint(x: p.x + d / 2 + 2, y: p.y), anchor: .leading)
            }
            if s.id == opt.selectedKey {
                inner.stroke(Path(ellipseIn: CGRect(x: p.x - 11, y: p.y - 11, width: 22, height: 22)),
                             with: .color(Theme.signal), lineWidth: 2)
            }
        }

        // nomi delle costellazioni
        if opt.constellations && opt.constellationLabels {
            let useFull = zoom >= 1.6
            for k in ConstellationCatalog.all {
                for ctr in k.centers {
                    let p = geo.rete(ra: ctr.ra, dec: ctr.dec)
                    guard screen.contains(p), hypot(p.x - c.x, p.y - c.y) < radius * 0.97 else { continue }
                    let text = useFull ? k.italian.uppercased() : k.id
                    inner.draw(Text(text).font(.system(size: useFull ? 9 : 8, weight: .semibold))
                                    .foregroundColor(Theme.brass.opacity(0.6)),
                               at: p, anchor: .center)
                }
            }
        }

        // Luna e Sole
        let moon = Astro.moon(jd)
        let pmoon = geo.rete(ra: moon.ra, dec: moon.dec)
        inner.fill(Path(ellipseIn: CGRect(x: pmoon.x - 5, y: pmoon.y - 5, width: 10, height: 10)), with: .color(Color(white: 0.92)))
        inner.draw(Text("Luna").font(.system(size: 8)).foregroundColor(Color.white.opacity(0.85)),
                   at: CGPoint(x: pmoon.x + 8, y: pmoon.y), anchor: .leading)

        let sun = Astro.sun(jd)
        let psun = geo.rete(ra: sun.ra, dec: sun.dec)
        inner.fill(Path(ellipseIn: CGRect(x: psun.x - 7, y: psun.y - 7, width: 14, height: 14)),
                   with: .color(Color(red: 1.0, green: 0.82, blue: 0.2)))
        inner.draw(Text("Sole").font(.system(size: 9, weight: .semibold)).foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.4)),
                   at: CGPoint(x: psun.x + 10, y: psun.y), anchor: .leading)

        // astro scelto
        let chosen = Astro.equatorial(of: opt.targetID, jd: jd)
        let pt0 = geo.rete(ra: chosen.ra, dec: chosen.dec)
        inner.stroke(Path(ellipseIn: CGRect(x: pt0.x - 9, y: pt0.y - 9, width: 18, height: 18)),
                     with: .color(Theme.signal), lineWidth: 2)

        // anello esterno: ore del giorno solare (12 in alto)
        g.stroke(face, with: .color(Theme.brass), lineWidth: 5)
        if zoom <= 3 {
            for hour in 0..<24 {
                let ang = Double(hour - 12) * 15 * rad
                let r1 = radius + 4
                let r2 = radius + 12
                var tick = Path()
                tick.move(to: CGPoint(x: c.x + r1 * CGFloat(sin(ang)), y: c.y - r1 * CGFloat(cos(ang))))
                tick.addLine(to: CGPoint(x: c.x + r2 * CGFloat(sin(ang)), y: c.y - r2 * CGFloat(cos(ang))))
                g.stroke(tick, with: .color(Theme.brass.opacity(0.9)), lineWidth: hour % 6 == 0 ? 2 : 1)
                if hour % 3 == 0 {
                    let r3 = radius + 22
                    g.draw(Text("\(hour)").font(.system(size: 9, weight: .medium)).foregroundColor(Theme.brass),
                           at: CGPoint(x: c.x + r3 * CGFloat(sin(ang)), y: c.y - r3 * CGFloat(cos(ang))), anchor: .center)
                }
            }
        }
    }

    /// Che cosa c'è sotto il dito: Sole, Luna, una stella o il nome di una costellazione.
    static func hitTest(_ p: CGPoint, geo: AstrolabeGeometry) -> SkyPick? {
        let jd = geo.jd
        let c = geo.center
        let radius = geo.radius
        func insideDisk(_ q: CGPoint) -> Bool { hypot(q.x - c.x, q.y - c.y) <= radius * 1.01 }
        func dist(_ q: CGPoint) -> Double { Double(hypot(q.x - p.x, q.y - p.y)) }

        let sun = Astro.sun(jd)
        let ps = geo.rete(ra: sun.ra, dec: sun.dec)
        if insideDisk(ps) && dist(ps) < 26 { return SkyPick(kind: .sun, key: "sun") }
        let moon = Astro.moon(jd)
        let pm = geo.rete(ra: moon.ra, dec: moon.dec)
        if insideDisk(pm) && dist(pm) < 26 { return SkyPick(kind: .moon, key: "moon") }

        var bestStar: String?
        var bestScore = Double.greatestFiniteMagnitude
        for s in StarCatalog.all {
            let pos = Astro.starPosition(ra: s.ra, dec: s.dec, jd: jd)
            let q = geo.rete(ra: pos.ra, dec: pos.dec)
            guard insideDisk(q) else { continue }
            let d = dist(q)
            guard d < 28 else { continue }
            let score = d + max(0, s.mag) * 2.5
            if score < bestScore {
                bestScore = score
                bestStar = s.id
            }
        }
        if let id = bestStar { return SkyPick(kind: .star, key: id) }

        var bestCon: String?
        var bestDist = Double.greatestFiniteMagnitude
        for k in ConstellationCatalog.all {
            for ctr in k.centers {
                let q = geo.rete(ra: ctr.ra, dec: ctr.dec)
                guard insideDisk(q) else { continue }
                let d = dist(q)
                if d < 50 && d < bestDist {
                    bestDist = d
                    bestCon = k.id
                }
            }
        }
        if let id = bestCon { return SkyPick(kind: .constellation, key: id) }
        return nil
    }
}

struct AstrolabeCanvasView: View {
    let lat: Double
    let lon: Double
    let date: Date
    var mode: AstrolabeMode = .classic
    var options: AstrolabeOptions

    var body: some View {
        GeometryReader { proxy in
            let geo = AstrolabeGeometry(size: proxy.size, zoom: 1, pan: .zero, mode: mode, lat: lat, lon: lon, date: date)
            Canvas { ctx, _ in
                AstrolabeRenderer.draw(ctx, geo: geo, opt: options)
            }
        }
    }
}

// MARK: - Schermata

struct AstrolabeView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var motion: MotionManager
    @State private var page = 0                    // 0 = fronte, 1 = dorso
    @State private var date = Date()
    @State private var live = true
    @State private var showFull = false
    @State private var showSky = false
    @State private var showPicker = false
    @AppStorage("astrolabeTarget") private var targetID = "sun"
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var lat: Double { sensors.location?.coordinate.latitude ?? 45.0 }
    private var lon: Double { sensors.location?.coordinate.longitude ?? 9.0 }

    private var inlineOptions: AstrolabeOptions {
        AstrolabeOptions(constellations: true, constellationLabels: false, starNames: true,
                         fullscreen: false, targetID: targetID, selectedKey: nil)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Lato", selection: $page) {
                    Text("Fronte").tag(0)
                    Text("Dorso (alidada)").tag(1)
                }
                .pickerStyle(.segmented)

                if page == 0 {
                    ZStack(alignment: .topTrailing) {
                        AstrolabeCanvasView(lat: lat, lon: lon, date: date, mode: .classic, options: inlineOptions)
                            .aspectRatio(1, contentMode: .fit)
                        VStack(alignment: .trailing, spacing: 4) {
                            Label("Tocca: ingrandisci", systemImage: "arrow.up.left.and.arrow.down.right")
                            Label("Tieni premuto: planetario", systemImage: "moon.stars")
                        }
                        .font(.caption.weight(.semibold))
                        .padding(8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { showFull = true }
                    .onLongPressGesture(minimumDuration: 0.6) { showSky = true }
                    .accessibilityAddTraits(.isButton)
                    .card()
                    timeControls
                } else {
                    backSide
                }

                targetPicker
                readout
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Astrolabio")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(timer) { _ in
            if live { date = Date() }
        }
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
        .task { await SkyDataLoader.shared.bootstrap() }
        .fullScreenCover(isPresented: $showFull) {
            FullScreenAstrolabe(lat: lat, lon: lon, date: $date, live: $live)
        }
        .background {
            Color.clear.fullScreenCover(isPresented: $showSky) {
                SkyMapView(lat: lat, lon: lon, date: $date, live: $live)
            }
        }
        .sheet(isPresented: $showPicker) {
            ObjectPickerSheet(selection: $targetID)
        }
    }

    // MARK: Controlli

    private var timeControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Ora reale", isOn: $live)
                .tint(Theme.brass)
                .onChange(of: live) { _, isLive in
                    if isLive { date = Date() }
                }
            if !live {
                DatePicker("Data e ora", selection: $date)
                HStack {
                    Button("−1 ora") { date = date.addingTimeInterval(-3600) }
                    Spacer()
                    Button("+1 ora") { date = date.addingTimeInterval(3600) }
                    Spacer()
                    Button("+1 giorno") { date = date.addingTimeInterval(86400) }
                }
                .font(.footnote)
            }
            Text("Tocca l'astrolabio per ingrandirlo: a schermo intero puoi zoomare, spostarlo, toccare stelle e costellazioni e girare la rete con il dito per cambiare l'ora. Tienilo premuto per aprire la mappa del cielo, che segue bussola e GPS. In alto c'è il sud, a sinistra l'est, a destra l'ovest.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private var targetPicker: some View {
        Button { showPicker = true } label: {
            HStack {
                Text("Astro").font(.subheadline)
                Spacer()
                Text(Astro.name(of: targetID)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brass)
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .card()
    }

    // MARK: Dorso

    private var backSide: some View {
        let r = Astro.reading(targetID, date: date, lat: lat, lon: lon)
        let measured = motion.sample.topElevation
        return VStack(spacing: 12) {
            AlidadeDial(elevation: measured, target: r.apparentAlt)
                .frame(maxWidth: 300)
            Text("Altezza del bordo superiore")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(Geo.degMin(measured))
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text("Direzione \(Int(motion.sample.topAzimuth.rounded()))° \(Geo.cardinal(motion.sample.topAzimuth))")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
            Text("Tieni il telefono dritto e punta il bordo superiore verso l'astro, come l'alidada dell'astrolabio. L'indice dorato è l'altezza prevista di \(Astro.name(of: targetID)): quando le due lancette coincidono stai guardando nella direzione giusta.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card()
        .onAppear { motion.start() }
    }

    // MARK: Dati dell'astro

    private var readout: some View {
        let r = Astro.reading(targetID, date: date, lat: lat, lon: lon)
        let events = Astro.riseSet(targetID, date: date, lat: lat, lon: lon)
        let sunReading = Astro.reading("sun", date: date, lat: lat, lon: lon)
        var solarHours = 12 + sunReading.hourAngle / 15
        if solarHours < 0 { solarHours += 24 }
        if solarHours >= 24 { solarHours -= 24 }
        let hh = Int(solarHours)
        let mm = Int((solarHours - Double(hh)) * 60)
        return VStack(alignment: .leading, spacing: 8) {
            Text(Astro.name(of: targetID)).font(.headline)
            LabeledContent("Altezza", value: Geo.degMin(r.apparentAlt))
            LabeledContent("Azimut", value: "\(Int(r.azimuth.rounded()))° \(Geo.cardinal(r.azimuth))")
            LabeledContent("Declinazione", value: Geo.degMin(r.dec))
            if events.rise != nil || events.set != nil || events.transit != nil {
                Divider().overlay(Color.white.opacity(0.1))
                if let rise = events.rise { LabeledContent("Sorge", value: rise.formatted(date: .omitted, time: .shortened)) }
                if let tr = events.transit { LabeledContent("Culmina", value: tr.formatted(date: .omitted, time: .shortened)) }
                if let set = events.set { LabeledContent("Tramonta", value: set.formatted(date: .omitted, time: .shortened)) }
            } else {
                Text(events.maxAltitude > 0 ? "Sempre sopra l'orizzonte oggi." : "Sempre sotto l'orizzonte oggi.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Divider().overlay(Color.white.opacity(0.1))
            LabeledContent("Ora solare vera", value: String(format: "%02d:%02d", hh, mm))
            if sensors.location == nil {
                Text("In attesa del GPS: uso una posizione di esempio (45° N, 9° E).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
        .card()
    }
}

// MARK: - Scelta dell'astro

struct ObjectPickerSheet: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var items: [SkyObject] {
        let sorted = StarCatalog.all.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        var list: [SkyObject] = [SkyObject(id: "sun", name: "Sole"), SkyObject(id: "moon", name: "Luna")]
        for s in sorted { list.append(SkyObject(id: s.id, name: s.name)) }
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return list }
        return list.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        NavigationStack {
            List(items) { item in
                Button {
                    selection = item.id
                    dismiss()
                } label: {
                    HStack {
                        Text(item.name)
                        Spacer()
                        if item.id == selection { Image(systemName: "checkmark").foregroundStyle(Theme.brass) }
                    }
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $query, prompt: "Cerca un astro")
            .navigationTitle("Astro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } }
            }
        }
    }
}

// MARK: - A schermo intero

struct FullScreenAstrolabe: View {
    let lat: Double
    let lon: Double
    @Binding var date: Date
    @Binding var live: Bool
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var loader = SkyDataLoader.shared
    @AppStorage("astrolabeTarget") private var targetID = "sun"
    @AppStorage("astrolabeMode") private var modeRaw = 0
    @AppStorage("astroShowConst") private var showConst = true
    @AppStorage("astroShowNames") private var showNames = true
    @AppStorage("astroShowAsterisms") private var showAsterisms = true
    @AppStorage("astroShowMilkyWay") private var showMilkyWay = true
    @AppStorage("astroArtMode") private var artModeRaw = 1
    @AppStorage("astroShowFaint") private var showFaint = true
    @AppStorage("astroOneFingerRotates") private var oneFingerRotates = true
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var pick: SkyPick?
    @State private var showSky = false
    @State private var showDate = false
    @State private var showHelp = false
    @State private var showOptions = false
    @State private var showSkyHint = true

    private var mode: AstrolabeMode { AstrolabeMode(rawValue: modeRaw) ?? .classic }

    var body: some View {
        let _ = loader.version
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { proxy in
                let size = proxy.size
                let geo = AstrolabeGeometry(size: size, zoom: zoom, pan: pan, mode: mode,
                                            lat: lat, lon: lon, date: date)
                let opt = AstrolabeOptions(constellations: showConst, constellationLabels: showConst, starNames: showNames,
                                           faintStars: showFaint, asterisms: showAsterisms, artMode: ArtMode(rawValue: artModeRaw) ?? .off,
                                           milkyWay: showMilkyWay,
                                           fullscreen: true, targetID: targetID, selectedKey: pick?.key)
                ZStack {
                    Canvas { ctx, _ in
                        AstrolabeRenderer.draw(ctx, geo: geo, opt: opt)
                    }
                    AstrolabeTouchLayer(
                        center: geo.center,
                        radius: geo.radius,
                        oneFingerRotates: oneFingerRotates,
                        onRotate: { deg in
                            // un giro completo della rete = un giorno siderale (23 h 56 min)
                            live = false
                            date = date.addingTimeInterval(deg / 360 * 86164.0905)
                        },
                        onPan: { d in
                            pan = CGSize(width: pan.width + d.width, height: pan.height + d.height)
                        },
                        onPinch: { factor, focus in
                            let newZoom = min(14, max(0.7, zoom * factor))
                            let f = newZoom / zoom
                            let c0 = CGPoint(x: size.width / 2 + pan.width, y: size.height / 2 + pan.height)
                            let c1 = CGPoint(x: focus.x - (focus.x - c0.x) * f, y: focus.y - (focus.y - c0.y) * f)
                            zoom = newZoom
                            pan = CGSize(width: c1.x - size.width / 2, height: c1.y - size.height / 2)
                        },
                        onTap: { p in
                            if let hit = AstrolabeRenderer.hitTest(p, geo: geo) { pick = hit }
                        },
                        onLongPress: { showSky = true }
                    )
                }
                .frame(width: size.width, height: size.height)
            }
            .ignoresSafeArea()

            VStack {
                topBar
                if let status = loader.status {
                    HStack(spacing: 8) {
                        if loader.busy { ProgressView() }
                        Text(status).font(.caption2)
                    }
                    .padding(8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                if showSkyHint {
                    Label("Tieni premuto sull'astrolabio per aprire il planetario: il cielo reale sopra di te, con bussola e GPS", systemImage: "hand.tap")
                        .font(.caption).multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .transition(.opacity)
                }
                Spacer()
                bottomBar
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .task { await loader.bootstrap() }
        .task {
            try? await Task.sleep(nanoseconds: 7_000_000_000)
            withAnimation { showSkyHint = false }
        }
        .sheet(item: $pick) { item in
            SkyPickSheet(pick: item, lat: lat, lon: lon, date: date)
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $showSky) {
            SkyMapView(lat: lat, lon: lon, date: $date, live: $live)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title).symbolRenderingMode(.hierarchical)
            }
            Picker("Vista", selection: $modeRaw) {
                Text("Classico").tag(0)
                Text("Tutto il cielo").tag(1)
            }
            .pickerStyle(.segmented)
            Button { showOptions = true } label: {
                Image(systemName: "slider.horizontal.3").font(.title2)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showOptions, arrowEdge: .top) {
                optionsPanel.presentationCompactAdaptation(.popover)
            }
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sheet(isPresented: $showHelp) { AstrolabeHelpSheet() }
    }

    private var optionsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Cosa mostrare").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
            optionRow("Costellazioni", $showConst)
            optionRow("Asterismi", $showAsterisms)
            artPicker
            optionRow("Via Lattea", $showMilkyWay)
            optionRow("Stelle deboli", $showFaint)
            optionRow("Nomi delle stelle", $showNames)
            Divider().padding(.vertical, 4)
            Button { Task { await loader.download() } } label: {
                Label("Scarica o aggiorna il catalogo", systemImage: "arrow.down.circle")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }.padding(.horizontal, 16)
            Button(role: .destructive) { loader.clearCache() } label: {
                Label("Elimina il catalogo scaricato", systemImage: "trash")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }.padding(.horizontal, 16)
            Button { resetView(); showOptions = false } label: {
                Label("Ripristina la vista", systemImage: "scope")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }.padding(.horizontal, 16).padding(.bottom, 8)
        }
        .buttonStyle(.plain)
        .frame(width: 320)
    }

    private var artPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Immagini delle costellazioni").font(.subheadline)
            HStack(spacing: 6) {
                artChoice("No", 0)
                artChoice("Al puntamento", 1)
                artChoice("Tutte", 2)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    private func artChoice(_ title: String, _ value: Int) -> some View {
        Button { artModeRaw = value } label: {
            Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(artModeRaw == value ? Theme.brass.opacity(0.9) : Color.gray.opacity(0.25),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .foregroundStyle(artModeRaw == value ? Color.black : Color.primary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func optionRow(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(isOn.wrappedValue ? Theme.brass : .secondary)
            }
            .frame(minHeight: 44).padding(.horizontal, 16).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            Text(date.formatted(date: .abbreviated, time: .shortened) + (live ? " · ora reale" : ""))
                .font(.caption.monospacedDigit())
            HStack(spacing: 8) {
                Button("−1 h") { step(-3600) }
                Button("Ora") {
                    live = true
                    date = Date()
                }
                Button("+1 h") { step(3600) }
                Menu {
                    Button("+1 anno") { jump(.year, 1) }
                    Button("+1 mese") { jump(.month, 1) }
                    Button("+1 settimana") { jump(.weekOfYear, 1) }
                    Button("+1 giorno") { jump(.day, 1) }
                    Button("−1 giorno") { jump(.day, -1) }
                    Button("−1 settimana") { jump(.weekOfYear, -1) }
                    Button("−1 mese") { jump(.month, -1) }
                    Button("−1 anno") { jump(.year, -1) }
                } label: { Label("Salta", systemImage: "forward.end") }
                Button { resetView() } label: { Image(systemName: "scope") }
            }
            .buttonStyle(.bordered)
            .tint(Theme.brass)
            HStack(spacing: 8) {
                Button { showDate = true } label: { Label("Data", systemImage: "calendar") }
                Toggle(isOn: $oneFingerRotates) {
                    Label(oneFingerRotates ? "1 dito: gira" : "1 dito: sposta",
                          systemImage: oneFingerRotates ? "arrow.triangle.2.circlepath" : "hand.draw")
                }
                .toggleStyle(.button)
                Button { showSky = true } label: { Label("Planetario", systemImage: "sparkles") }
                Button { showHelp = true } label: { Image(systemName: "questionmark.circle") }
            }
            .buttonStyle(.bordered)
            .tint(Theme.brass)
            .font(.footnote)
            Text(oneFingerRotates
                 ? "1 dito dentro il disco: gira la rete e cambia l'ora (un giro = un giorno). 2 dita: sposta e zooma. Tocca un astro per i dettagli; tieni premuto per aprire il planetario."
                 : "1 dito o 2 dita: sposta tutto. Pizzica per zoomare. Tocca un astro per i dettagli; tieni premuto per aprire il planetario.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sheet(isPresented: $showDate) {
            NavigationStack {
                DatePicker("Data e ora", selection: Binding(get: { date }, set: { live = false; date = $0 }))
                    .datePickerStyle(.graphical)
                    .padding()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { showDate = false } } }
                    .navigationTitle("Quando guardare il cielo")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.large])
        }
    }

    private func step(_ seconds: TimeInterval) {
        live = false
        date = date.addingTimeInterval(seconds)
    }

    private func jump(_ component: Calendar.Component, _ n: Int) {
        live = false
        date = Calendar.current.date(byAdding: component, value: n, to: date) ?? date
    }

    private func resetView() {
        zoom = 1
        pan = .zero
    }
}

// MARK: - Dorso: quadrante con alidada

struct AlidadeDial: View {
    let elevation: Double
    let target: Double

    private func clockAngle(_ e: Double) -> Double { 90 - max(-10, min(90, e)) }

    var body: some View {
        SquareReader { s in
            let r = s / 2
            return ZStack {
                MetalBezel(light: Color(red: 0.96, green: 0.82, blue: 0.48), dark: Color(red: 0.42, green: 0.30, blue: 0.09))
                Circle()
                    .fill(RadialGradient(colors: [Color(red: 0.98, green: 0.94, blue: 0.84), Color(red: 0.80, green: 0.72, blue: 0.54)],
                                         center: .center, startRadius: 0, endRadius: r))
                    .padding(r * 0.07)
                ArcTicks(startAngle: 0, endAngle: 100, count: 110, length: 0.03)
                    .stroke(Color(red: 0.24, green: 0.15, blue: 0.08).opacity(0.7), lineWidth: 0.8)
                    .padding(r * 0.12)
                ArcTicks(startAngle: 0, endAngle: 90, count: 9, length: 0.07)
                    .stroke(Color(red: 0.24, green: 0.15, blue: 0.08), lineWidth: 2)
                    .padding(r * 0.12)
                DialLabelsView(labels: stride(from: 0, through: 90, by: 10).map {
                    DialLabel(text: "\($0)", angle: clockAngle(Double($0)), color: Color(red: 0.24, green: 0.15, blue: 0.08))
                }, radiusFraction: 0.74, fontScale: 0.11, design: .serif, upright: true)

                // indice dell'altezza prevista
                HandShape(length: 0.86, width: 0.015, tail: 0)
                    .fill(Theme.brass)
                    .rotationEffect(.degrees(clockAngle(target)))
                // alidada (altezza misurata)
                HandShape(length: 0.9, width: 0.035, tail: 0.25)
                    .fill(Color(red: 0.24, green: 0.15, blue: 0.08))
                    .rotationEffect(.degrees(clockAngle(elevation)))
                    .animation(.easeOut(duration: 0.1), value: elevation)
                CenterCap(size: r * 0.12)
                GlassShine().padding(r * 0.07)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}


// MARK: - Come funziona

struct AstrolabeHelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    help("Il disco fisso (timpano)", "È disegnato per la latitudine del tuo luogo. Le circonferenze sono le altezze sull'orizzonte (di 10° in 10°), le linee che le attraversano sono le direzioni (azimut). Il bordo più marcato è l'orizzonte: ciò che sta al suo interno è visibile, il resto è sotto l'orizzonte.")
                    help("La rete (il cerchio interno)", "È il cielo stellato: porta le stelle con i nomi, le figure delle costellazioni e l'eclittica (la linea color ottone, il cammino annuo del Sole). Gira sopra il timpano mentre passano le ore. A schermo intero la ruoti con un dito: trascina in cerchio attorno al centro e l'ora e la data cambiano di conseguenza (un giro completo = un giorno siderale, 23 h 56 min). Con due dita sposti l'intero astrolabio e pizzicando lo ingrandisci; il pulsante «1 dito» cambia il comportamento del dito singolo (gira la rete oppure sposta tutto).")
                    help("Leggere il cielo", "Una stella è visibile quando cade dentro il cerchio bianco dell'orizzonte; la circonferenza su cui si trova ne dà l'altezza. Le linee tratteggiate azzurre sono i confini del crepuscolo civile, nautico e astronomico (Sole a −6°, −12°, −18°). Girando la rete vedi quando il Sole attraversa l'orizzonte: alba e tramonto.")
                    help("Crediti delle illustrazioni", "Le immagini delle costellazioni sono tavole in stile atlante celeste create con l'intelligenza artificiale (Gemini), ritagliate e adattate alle dimensioni di ogni costellazione.")
                    help("Più stelle, asterismi e figure", "Ingrandendo compaiono stelle sempre più deboli (fino alla sesta magnitudine, il limite dell'occhio nudo). Dal pannello in alto (icona con i cursori) puoi attivare o spegnere costellazioni, asterismi (i disegni popolari come il Grande Carro o il Triangolo estivo, tratteggiati in arancio), la Via Lattea e le immagini delle costellazioni, che puoi mostrare tutte insieme oppure solo quella al centro dello schermo («Al puntamento»). Le immagini sono tavole in stile atlante celeste create con l'intelligenza artificiale, disponibili per 88 costellazioni. Il catalogo esteso si scarica la prima volta da Internet e poi resta sul telefono.")
                    help("Scegliere data e ora", "Il pulsante «Data» apre un calendario: puoi vedere il cielo di qualsiasi giorno, nel passato o nel futuro. «Ora» riporta all'istante attuale.")
                    help("Il planetario con bussola e GPS", "Tenendo premuto l'astrolabio (o col pulsante «Planetario») si apre il planetario, cioè la mappa del cielo: il telefono diventa una finestra sulle stelle, orientata con bussola e giroscopio e centrata sul tuo luogo preso dal GPS.")
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Come funziona")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } } }
        }
    }

    private func help(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).foregroundStyle(Theme.brass)
            Text(text).font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
