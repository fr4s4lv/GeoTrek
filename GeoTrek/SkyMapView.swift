import SwiftUI

// MARK: - Proiezione stereografica del cielo

struct SkyProjection {
    let az0: Double
    let alt0: Double
    let fov: Double
    let size: CGSize

    private let f: (Double, Double, Double)
    private let r: (Double, Double, Double)
    private let u: (Double, Double, Double)

    init(az0: Double, alt0: Double, fov: Double, size: CGSize) {
        self.az0 = az0
        self.alt0 = alt0
        self.fov = fov
        self.size = size
        let a = az0 * Astro.rad, h = alt0 * Astro.rad
        f = (sin(a) * cos(h), cos(a) * cos(h), sin(h))
        r = (cos(a), -sin(a), 0)
        u = (-sin(a) * sin(h), -cos(a) * sin(h), cos(h))
    }

    /// Pixel per radiante al centro dello schermo.
    var scale: CGFloat {
        CGFloat(min(size.width, size.height) / 2) / CGFloat(2 * tan(fov * Astro.rad / 4))
    }

    /// Vettore nel sistema della camera (x destra, y alto, z davanti) di un punto orizzontale (est, nord, alto).
    func camera(east: Double, north: Double, up: Double) -> (x: Double, y: Double, z: Double) {
        (east * r.0 + north * r.1 + up * r.2,
         east * u.0 + north * u.1 + up * u.2,
         east * f.0 + north * f.1 + up * f.2)
    }

    /// Dal vettore camera allo schermo (proiezione stereografica); richiede z > -1.
    func screen(_ v: (x: Double, y: Double, z: Double)) -> CGPoint {
        let k = 2 / (1 + v.z)
        let s = Double(scale)
        return CGPoint(x: size.width / 2 + CGFloat(s * k * v.x), y: size.height / 2 - CGFloat(s * k * v.y))
    }

    /// Proietta un vettore già in coordinate orizzontali (est, nord, alto), senza trigonometria.
    func project(east: Double, north: Double, up: Double) -> CGPoint? {
        let x = east * r.0 + north * r.1 + up * r.2
        let y = east * u.0 + north * u.1 + up * u.2
        let z = east * f.0 + north * f.1 + up * f.2
        if z < -0.97 { return nil }
        let k = 2 / (1 + z)
        let s = Double(scale)
        return CGPoint(x: size.width / 2 + CGFloat(s * k * x), y: size.height / 2 - CGFloat(s * k * y))
    }

    func project(az: Double, alt: Double) -> CGPoint? {
        let a = az * Astro.rad, h = alt * Astro.rad
        let v = (sin(a) * cos(h), cos(a) * cos(h), sin(h))
        let x = v.0 * r.0 + v.1 * r.1 + v.2 * r.2
        let y = v.0 * u.0 + v.1 * u.1 + v.2 * u.2
        let z = v.0 * f.0 + v.1 * f.1 + v.2 * f.2
        if z < -0.97 { return nil }
        let k = 2 / (1 + z)
        let s = Double(scale)
        return CGPoint(x: size.width / 2 + CGFloat(s * k * x), y: size.height / 2 - CGFloat(s * k * y))
    }
}

// MARK: - Scena (calcolata a ogni disegno)

struct SkyScene {
    struct StarDot { let info: StarInfo; let point: CGPoint; let alt: Double; let az: Double }
    struct Label { let info: ConstellationInfo; let point: CGPoint }

    var stars: [String: StarDot] = [:]
    var constellations: [Label] = []
    struct PlanetDot { let planet: Planet; let point: CGPoint; let alt: Double; let magnitude: Double }
    var planets: [PlanetDot] = []
    var sun: (point: CGPoint, alt: Double)?
    var moon: (point: CGPoint, alt: Double)?

    static func build(proj: SkyProjection, date: Date, lat: Double, lon: Double) -> SkyScene {
        let jd = Astro.julianDate(date)
        var scene = SkyScene()
        for s in StarCatalog.all {
            let p = Astro.starPosition(ra: s.ra, dec: s.dec, jd: jd)
            let h = Astro.horizontal(ra: p.ra, dec: p.dec, jd: jd, lat: lat, lon: lon)
            if let pt = proj.project(az: h.az, alt: h.alt) {
                scene.stars[s.id] = StarDot(info: s, point: pt, alt: h.alt, az: h.az)
            }
        }
        for k in ConstellationCatalog.all {
            for c in k.centers {
                let p = Astro.starPosition(ra: c.ra, dec: c.dec, jd: jd)
                let h = Astro.horizontal(ra: p.ra, dec: p.dec, jd: jd, lat: lat, lon: lon)
                if let pt = proj.project(az: h.az, alt: h.alt) {
                    scene.constellations.append(Label(info: k, point: pt))
                }
            }
        }
        for p in Planet.observable {
            let pos = Ephemeris.position(p, jd: jd)
            let h = Astro.horizontal(ra: pos.ra, dec: pos.dec, jd: jd, lat: lat, lon: lon)
            if let pt = proj.project(az: h.az, alt: h.alt) {
                scene.planets.append(PlanetDot(planet: p, point: pt, alt: h.alt, magnitude: pos.magnitude))
            }
        }
        let s = Astro.sun(jd)
        let hs = Astro.horizontal(ra: s.ra, dec: s.dec, jd: jd, lat: lat, lon: lon)
        if let pt = proj.project(az: hs.az, alt: hs.alt) { scene.sun = (pt, hs.alt) }
        let m = Astro.moon(jd)
        let hm = Astro.horizontal(ra: m.ra, dec: m.dec, jd: jd, lat: lat, lon: lon)
        if let pt = proj.project(az: hm.az, alt: hm.alt) { scene.moon = (pt, hm.alt) }
        return scene
    }

    func hit(_ p: CGPoint, within maxDistance: CGFloat = 30) -> SkyPick? {
        var best: (SkyPick, CGFloat)?
        func consider(_ pick: SkyPick, _ pt: CGPoint, bonus: CGFloat = 0) {
            let d = hypot(pt.x - p.x, pt.y - p.y) - bonus
            if d < maxDistance, d < (best?.1 ?? .infinity) { best = (pick, d) }
        }
        for dot in stars.values {
            consider(SkyPick(kind: .star, key: dot.info.id), dot.point, bonus: CGFloat(max(0, 3 - dot.info.mag)) * 2)
        }
        for pl in planets { consider(SkyPick(kind: .planet, key: pl.planet.rawValue), pl.point, bonus: 8) }
        if let s = sun { consider(SkyPick(kind: .sun, key: "sun"), s.point, bonus: 6) }
        if let m = moon { consider(SkyPick(kind: .moon, key: "moon"), m.point, bonus: 6) }
        // le costellazioni vincono solo se non c'è nessuna stella vicina
        if best == nil {
            for l in constellations {
                consider(SkyPick(kind: .constellation, key: l.info.id), l.point, bonus: 0)
            }
        }
        return best?.0
    }
}

// MARK: - Mappa del cielo con bussola e GPS

struct SkyMapView: View {
    let lat: Double
    let lon: Double
    @Binding var date: Date
    @Binding var live: Bool
    @EnvironmentObject private var motion: MotionManager
    @Environment(\.dismiss) private var dismiss

    @AppStorage("skyUseSensors") private var useSensors = true
    @AppStorage("skyShowNames") private var showNames = true
    @AppStorage("skyShowLines") private var showLines = true
    @AppStorage("skyShowConstNames") private var showConstNames = true
    @AppStorage("skyShowMilkyWay") private var showMilkyWay = true
    @AppStorage("skyArtMode") private var artModeRaw = 1
    @AppStorage("skyArtStyle") private var artStyleRaw = 0
    @AppStorage("skyTwinkle") private var twinkle = false
    @State private var dust: [DustPoint] = []
    @AppStorage("skyGridEq") private var gridEq = false
    @AppStorage("skyGridAz") private var gridAz = false
    @AppStorage("skyNight") private var nightMode = false
    @State private var target: GoTarget?
    @State private var showSearch = false
    @State private var timeScale: Double = 1
    private let fastTimer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    @AppStorage("skyShowAsterisms") private var showAsterisms = false
    @State private var manualAz = 180.0
    @State private var manualAlt = 35.0
    @State private var smoothAz = 180.0
    @State private var smoothAlt = 35.0
    @State private var fov = 70.0
    @State private var showOptions = false
    @State private var pinch = 1.0
    @State private var dragStart: (Double, Double)?
    @State private var pick: SkyPick?
    @State private var showDate = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var effFov: Double { min(140, max(12, fov / pinch)) }
    @ObservedObject private var loader = SkyDataLoader.shared
    private var viewAz: Double { useSensors ? smoothAz : manualAz }
    private var viewAlt: Double { useSensors ? smoothAlt : manualAlt }

    var body: some View {
        let _ = loader.version
        ZStack {
            LinearGradient(colors: [Color(red: 0.008, green: 0.012, blue: 0.035),
                                    Color(red: 0.015, green: 0.026, blue: 0.065),
                                    Color(red: 0.035, green: 0.05, blue: 0.10)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            GeometryReader { proxy in
                let proj = SkyProjection(az0: viewAz, alt0: viewAlt, fov: effFov, size: proxy.size)
                TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !twinkle)) { tl in
                    Canvas(rendersAsynchronously: true) { ctx, size in
                        draw(ctx, size: size, proj: proj, time: twinkle ? tl.date.timeIntervalSinceReferenceDate : 0)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { v in
                            guard !useSensors else { return }
                            if dragStart == nil { dragStart = (manualAz, manualAlt) }
                            let ppd = Double(proj.scale) * Astro.rad
                            let base = dragStart ?? (manualAz, manualAlt)
                            manualAz = Geo.normalized(base.0 - Double(v.translation.width) / ppd)
                            manualAlt = max(-20, min(90, base.1 + Double(v.translation.height) / ppd))
                        }
                        .onEnded { _ in dragStart = nil }
                )
                .simultaneousGesture(
                    MagnifyGesture()
                        .onChanged { pinch = $0.magnification }
                        .onEnded { v in
                            fov = min(140, max(12, fov / v.magnification))
                            pinch = 1
                        }
                )
                .simultaneousGesture(
                    SpatialTapGesture().onEnded { v in
                        let scene = SkyScene.build(proj: proj, date: date, lat: lat, lon: lon)
                        if let hit = scene.hit(v.location) { pick = hit }
                    }
                )
            }
            .ignoresSafeArea()

            VStack {
                topBar
                if let t = target { guideChip(t) }
                Spacer()
                bottomBar
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .colorMultiply(nightMode ? Color(red: 1.0, green: 0.14, blue: 0.08) : Color.white)
        .preferredColorScheme(.dark)
        .task { await SkyDataLoader.shared.bootstrap() }
        .task(id: loader.version) {
            let rings = SkyDataStore.snapshot.milkyWay
            let made = await Task.detached(priority: .utility) { MilkyWayDust.generate(rings: rings) }.value
            dust = made
        }
        .onAppear { motion.start() }
        .onReceive(motion.$sample) { s in
            let rawAz = s.cameraAzimuth
            let rawAlt = s.cameraElevation
            smoothAz = Geo.normalized(smoothAz + Geo.wrap180(rawAz - smoothAz) * 0.25)
            smoothAlt += (rawAlt - smoothAlt) * 0.25
        }
        .onReceive(timer) { _ in if live { date = Date() } }
        .onReceive(fastTimer) { _ in
            if timeScale != 1 {
                live = false
                date = date.addingTimeInterval(timeScale * 0.1)
            }
        }
        .sheet(isPresented: $showSearch) {
            GoToSheet { t in
                target = t
                let jd = Astro.julianDate(date)
                if !useSensors, let h = t.horizontal(jd: jd, lat: lat, lon: lon) {
                    manualAz = h.az
                    manualAlt = max(-20, min(90, h.alt))
                }
            }
        }
        .sheet(item: $pick) { item in
            SkyPickSheet(pick: item, lat: lat, lon: lon, date: date)
                .presentationDetents([.medium, .large])
        }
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

    // MARK: Disegno

    private func draw(_ ctx: GraphicsContext, size: CGSize, proj: SkyProjection, time: Double) {
        let scene = SkyScene.build(proj: proj, date: date, lat: lat, lon: lon)

        // anelli di altezza e orizzonte
        func ring(_ alt: Double, color: Color, width: CGFloat) {
            var path = Path()
            var pen = false
            for az in stride(from: 0.0, through: 360.0, by: 2.0) {
                if let p = proj.project(az: az, alt: alt),
                   abs(p.x) < size.width * 6, abs(p.y) < size.height * 6 {
                    if pen { path.addLine(to: p) } else { path.move(to: p); pen = true }
                } else {
                    pen = false
                }
            }
            ctx.stroke(path, with: .color(color), lineWidth: width)
        }
        ring(30, color: .white.opacity(0.07), width: 0.6)
        ring(60, color: .white.opacity(0.07), width: 0.6)
        ring(0, color: Theme.brass.opacity(0.85), width: 1.6)

        // griglia altazimutale
        if gridAz {
            var path = Path()
            for alt in stride(from: -15.0, through: 75.0, by: 15.0) where alt != 0 {
                var pen = false
                for az in stride(from: 0.0, through: 360.0, by: 3.0) {
                    if let p = proj.project(az: az, alt: alt), abs(p.x) < size.width * 6, abs(p.y) < size.height * 6 {
                        if pen { path.addLine(to: p) } else { path.move(to: p); pen = true }
                    } else { pen = false }
                }
            }
            for az in stride(from: 0.0, to: 360.0, by: 30.0) {
                var pen = false
                for alt in stride(from: -15.0, through: 90.0, by: 3.0) {
                    if let p = proj.project(az: az, alt: alt), abs(p.x) < size.width * 6, abs(p.y) < size.height * 6 {
                        if pen { path.addLine(to: p) } else { path.move(to: p); pen = true }
                    } else { pen = false }
                }
            }
            ctx.stroke(path, with: .color(Color(red: 0.45, green: 0.85, blue: 0.55).opacity(0.28)), lineWidth: 0.7)
        }

        // griglia equatoriale
        if gridEq {
            let jdG = Astro.julianDate(date)
            func gpt(_ ra: Double, _ dec: Double) -> CGPoint? {
                let p = Astro.starPosition(ra: ra, dec: dec, jd: jdG)
                let h = Astro.horizontal(ra: p.ra, dec: p.dec, jd: jdG, lat: lat, lon: lon)
                guard let pt = proj.project(az: h.az, alt: h.alt), abs(pt.x) < size.width * 6, abs(pt.y) < size.height * 6 else { return nil }
                return pt
            }
            var path = Path()
            var equator = Path()
            for dec in stride(from: -75.0, through: 75.0, by: 15.0) {
                var pen = false
                for ra in stride(from: 0.0, through: 360.0, by: 4.0) {
                    if let p = gpt(ra, dec) {
                        if dec == 0 {
                            if pen { equator.addLine(to: p) } else { equator.move(to: p); pen = true }
                        } else {
                            if pen { path.addLine(to: p) } else { path.move(to: p); pen = true }
                        }
                    } else { pen = false }
                }
            }
            for ra in stride(from: 0.0, to: 360.0, by: 15.0) {
                var pen = false
                for dec in stride(from: -88.0, through: 88.0, by: 4.0) {
                    if let p = gpt(ra, dec) {
                        if pen { path.addLine(to: p) } else { path.move(to: p); pen = true }
                    } else { pen = false }
                }
            }
            let gridColor = Color(red: 0.4, green: 0.7, blue: 1.0)
            ctx.stroke(path, with: .color(gridColor.opacity(0.28)), lineWidth: 0.7)
            ctx.stroke(equator, with: .color(gridColor.opacity(0.6)), lineWidth: 1.1)
        }

        // punti cardinali sull'orizzonte
        let cardinals: [(String, Double)] = [("N", 0), ("NE", 45), ("E", 90), ("SE", 135), ("S", 180), ("SO", 225), ("O", 270), ("NO", 315)]
        for (label, az) in cardinals {
            if let p = proj.project(az: az, alt: 0) {
                let big = label.count == 1
                let t = Text(label).font(.system(size: big ? 17 : 12, weight: .bold)).foregroundColor(big ? Theme.brass : Theme.brass.opacity(0.7))
                ctx.draw(t, at: CGPoint(x: p.x, y: p.y - 14))
            }
        }
        if let z = proj.project(az: 0, alt: 90) {
            ctx.stroke(Path(ellipseIn: CGRect(x: z.x - 5, y: z.y - 5, width: 10, height: 10)), with: .color(.white.opacity(0.35)), lineWidth: 1)
            ctx.draw(Text("zenit").font(.system(size: 9)).foregroundColor(.white.opacity(0.4)), at: CGPoint(x: z.x, y: z.y + 13))
        }

        // catalogo esteso: stelle deboli, tutte le linee delle costellazioni e asterismi
        let data = SkyDataStore.snapshot
        let jdNow = Astro.julianDate(date)
        func screenPoint(_ q: SkyPoint) -> (pt: CGPoint, alt: Double)? {
            let p = Astro.starPosition(ra: q.ra, dec: q.dec, jd: jdNow)
            let h = Astro.horizontal(ra: p.ra, dec: p.dec, jd: jdNow, lat: lat, lon: lon)
            guard let pt = proj.project(az: h.az, alt: h.alt),
                  abs(pt.x) < size.width * 8, abs(pt.y) < size.height * 8 else { return nil }
            return (pt, h.alt)
        }
        let view = CGRect(origin: .zero, size: size).insetBy(dx: -30, dy: -30)
        // Via Lattea sfumata
        if showMilkyWay && !data.milkyWay.isEmpty {
            let pxPerDeg = size.width / CGFloat(max(effFov, 10))
            MilkyWayRenderer.drawClipped(ctx, rings: data.milkyWay, blur: min(16, max(3, pxPerDeg * 1.3)),
                                         boost: effFov <= 50 ? 1.25 : 1.0, camera: { ra, dec in
                let p = Astro.starPosition(ra: ra, dec: dec, jd: jdNow)
                let h = Astro.horizontal(ra: p.ra, dec: p.dec, jd: jdNow, lat: lat, lon: lon)
                let a = h.az * Astro.rad, e = h.alt * Astro.rad
                return proj.camera(east: sin(a) * cos(e), north: cos(a) * cos(e), up: sin(e))
            }, screen: { proj.screen($0) })
        }

        // granulosità della Via Lattea
        if showMilkyWay && !dust.isEmpty {
            // indici 0…2 luce fredda, 3…5 luce calda (centro galattico), 6 polvere scura
            var layers = [Path](repeating: Path(), count: 8)
            let dr: CGFloat = effFov <= 40 ? 0.9 : 0.6
            let dk: CGFloat = effFov <= 40 ? 7 : 4.5
            // rotazione equatoriale → orizzontale calcolata una volta per disegno
            let lstRad = (Astro.gmst(jdNow) + lon) * Astro.rad
            let cT = cos(lstRad), sT = sin(lstRad)
            let sP = sin(lat * Astro.rad), cP = cos(lat * Astro.rad)
            for d in dust {
                let hx = cT * d.vx + sT * d.vy          // cosδ·cosH
                let hy = sT * d.vx - cT * d.vy          // cosδ·sinH
                let east = -hy
                let north = cP * d.vz - sP * hx
                let up = sP * d.vz + cP * hx
                guard up > -0.09, let pt = proj.project(east: east, north: north, up: up), view.contains(pt) else { continue }
                let q = (pt: pt, alt: 0.0)
                if d.level == 3 {
                    layers[6].addEllipse(in: CGRect(x: q.pt.x - dk, y: q.pt.y - dk, width: dk * 2, height: dk * 2))
                    let dk2 = dk * 0.55
                    layers[7].addEllipse(in: CGRect(x: q.pt.x - dk2, y: q.pt.y - dk2, width: dk2 * 2, height: dk2 * 2))
                } else {
                    layers[d.level + (d.warm ? 3 : 0)].addEllipse(in: CGRect(x: q.pt.x - dr, y: q.pt.y - dr, width: dr * 2, height: dr * 2))
                }
            }
            // prima la polvere scura (con sfumatura), poi le polveri luminose
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: dk * 0.9))
                l.fill(layers[6], with: .color(Color(red: 0.01, green: 0.015, blue: 0.04).opacity(0.32)))
                l.fill(layers[7], with: .color(Color(red: 0.01, green: 0.015, blue: 0.04).opacity(0.22)))
            }
            let dustAlpha: [Double] = [0.18, 0.26, 0.36]
            for i in 0..<3 {
                ctx.fill(layers[i], with: .color(Color(red: 0.84, green: 0.89, blue: 1.0).opacity(dustAlpha[i])))
                ctx.fill(layers[i + 3], with: .color(Color(red: 1.0, green: 0.90, blue: 0.70).opacity(dustAlpha[i] * 1.15)))
            }
        }

        // immagini delle costellazioni (Hevelius, 1690)
        if let style = AnchoredArtStyle(rawValue: artStyleRaw) {
            AnchoredArt.draw(ctx, in: CGRect(origin: .zero, size: size), opacity: 0.5,
                             mode: ArtMode(rawValue: artModeRaw) ?? .off, style: style,
                             stars: data.hip) { ra, dec in
                screenPoint(SkyPoint(ra: ra, dec: dec))?.pt
            }
        } else {
            ConstellationArt.draw(ctx, in: CGRect(origin: .zero, size: size), opacity: 0.38,
                                  mode: ArtMode(rawValue: artModeRaw) ?? .off) { ra, dec in
                screenPoint(SkyPoint(ra: ra, dec: dec))?.pt
            }
        }

        if !data.stars.isEmpty {
            let magLimit: Double = effFov <= 30 ? 6.5 : (effFov <= 50 ? 6.2 : (effFov <= 80 ? 5.5 : 4.8))
            var groups: [Int: Path] = [:]
            var dim = Path()
            var halos: [(pt: CGPoint, mag: Double, ci: Int, tw: Double)] = []
            for st in data.stars {
                if st.mag > magLimit { break }
                guard let q = screenPoint(SkyPoint(ra: st.ra, dec: st.dec)), view.contains(q.pt) else { continue }
                let tw = StarTwinkle.factor(ra: st.ra, dec: st.dec, alt: q.alt, time: time, mag: st.mag)
                let r = CGFloat(max(0.55, 2.3 - 0.3 * st.mag) * (0.92 + 0.08 * tw))
                let rect = CGRect(x: q.pt.x - r, y: q.pt.y - r, width: r * 2, height: r * 2)
                if q.alt < 0 { dim.addEllipse(in: rect); continue }
                let ci = StarTwinkle.colorIndex(st.bv)
                if st.mag < 2.6 { halos.append((q.pt, st.mag, ci, tw)) }
                let mb = st.mag < 3 ? 0 : (st.mag < 4.5 ? 1 : 2)
                let tb = time == 0 ? 2 : max(0, min(4, Int(((tw - 0.55) / 0.9 * 5).rounded(.down))))
                groups[(ci * 3 + mb) * 5 + tb, default: Path()].addEllipse(in: rect)
            }
            let baseAlpha: [Double] = [0.95, 0.74, 0.5]
            for (key, p) in groups {
                let tb = key % 5
                let mb = (key / 5) % 3
                let ci = key / 15
                let tf: Double = time == 0 ? 1.0 : 0.55 + 0.9 * (Double(tb) + 0.5) / 5.0
                ctx.fill(p, with: .color(StarTwinkle.tints[ci].opacity(min(1, baseAlpha[mb] * tf))))
            }
            ctx.fill(dim, with: .color(Color(red: 0.95, green: 0.95, blue: 1.0).opacity(0.25)))
            // aloni e piccole croci di diffrazione per le stelle più brillanti
            for h in halos {
                let tint = StarTwinkle.tints[h.ci]
                let strength = min(1.0, max(0.2, (2.8 - h.mag) / 3.4))
                let rad = CGFloat(7 + 7 * strength) * CGFloat(0.9 + 0.1 * h.tw)
                let g = Gradient(colors: [tint.opacity(0.42 * strength * min(1.3, h.tw)), tint.opacity(0.10 * strength), tint.opacity(0)])
                ctx.fill(Path(ellipseIn: CGRect(x: h.pt.x - rad, y: h.pt.y - rad, width: rad * 2, height: rad * 2)),
                         with: .radialGradient(g, center: h.pt, startRadius: 0, endRadius: rad))
                if h.mag < 1.2 {
                    let len = rad * 1.5
                    var sp = Path()
                    sp.move(to: CGPoint(x: h.pt.x - len, y: h.pt.y)); sp.addLine(to: CGPoint(x: h.pt.x + len, y: h.pt.y))
                    sp.move(to: CGPoint(x: h.pt.x, y: h.pt.y - len)); sp.addLine(to: CGPoint(x: h.pt.x, y: h.pt.y + len))
                    ctx.stroke(sp, with: .color(tint.opacity(0.22 * strength)), lineWidth: 0.6)
                }
            }
        }
        if showLines && !data.constellationLines.isEmpty {
            var path = Path()
            for poly in data.constellationLines {
                var pen = false
                for q in poly {
                    if let s = screenPoint(q) {
                        if pen { path.addLine(to: s.pt) } else { path.move(to: s.pt); pen = true }
                    } else { pen = false }
                }
            }
            ctx.stroke(path, with: .color(Color(red: 0.45, green: 0.62, blue: 0.95).opacity(0.4)), lineWidth: 0.9)
        }
        if showAsterisms {
            let astColor = Color(red: 0.98, green: 0.72, blue: 0.38)
            let dash = StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 3])
            if !data.asterisms.isEmpty {
                for a in data.asterisms {
                    var path = Path()
                    var firstPoint: CGPoint?
                    for poly in a.lines {
                        var pen = false
                        for q in poly {
                            if let s = screenPoint(q) {
                                if firstPoint == nil { firstPoint = s.pt }
                                if pen { path.addLine(to: s.pt) } else { path.move(to: s.pt); pen = true }
                            } else { pen = false }
                        }
                    }
                    ctx.stroke(path, with: .color(astColor.opacity(0.55)), style: dash)
                    if effFov <= 90, !a.name.isEmpty, let fp = firstPoint, view.contains(fp) {
                        ctx.draw(Text(AsterismNames.italian(a.name)).font(.system(size: 10).italic()).foregroundColor(astColor.opacity(0.85)),
                                 at: CGPoint(x: fp.x, y: fp.y - 10))
                    }
                }
            } else {
                var path = Path()
                for a in BuiltInAsterisms.all {
                    for ids in a.lines {
                        var pen = false
                        for id in ids {
                            if let d = scene.stars[id] {
                                if pen { path.addLine(to: d.point) } else { path.move(to: d.point); pen = true }
                            } else { pen = false }
                        }
                    }
                }
                ctx.stroke(path, with: .color(astColor.opacity(0.55)), style: dash)
            }
        }

        // figure delle costellazioni
        if showLines && data.constellationLines.isEmpty {
            var path = Path()
            for (_, polylines) in ConstellationFigures.lines {
                for line in polylines {
                    var pen = false
                    for id in line {
                        if let d = scene.stars[id] {
                            if pen { path.addLine(to: d.point) } else { path.move(to: d.point); pen = true }
                        } else {
                            pen = false
                        }
                    }
                }
            }
            ctx.stroke(path, with: .color(Color(red: 0.45, green: 0.62, blue: 0.95).opacity(0.45)), lineWidth: 0.9)
        }

        // nomi delle costellazioni
        if showConstNames && effFov <= 120 {
            for l in scene.constellations {
                let t = Text(l.info.italian.uppercased()).font(.system(size: 10, weight: .semibold)).foregroundColor(Theme.brass.opacity(0.65))
                ctx.draw(t, at: l.point)
            }
        }

        // stelle
        let labelLimit: Double = effFov <= 30 ? 6.5 : (effFov <= 50 ? 4.0 : (effFov <= 80 ? 2.6 : 1.6))
        for dot in scene.stars.values {
            let mag = dot.info.mag
            let tw = StarTwinkle.factor(ra: dot.info.ra, dec: dot.info.dec, alt: dot.alt, time: time)
            let radius = CGFloat(max(1.1, 4.0 - 0.5 * max(mag, -1.5)) * (0.94 + 0.06 * tw))
            let alpha: Double = (dot.alt < 0 ? 0.28 : 1.0) * min(1.0, 0.65 + 0.35 * tw)
            let rect = CGRect(x: dot.point.x - radius, y: dot.point.y - radius, width: radius * 2, height: radius * 2)
            if mag < 2.8 {
                let hr: CGFloat = radius * (mag < 1 ? 5.5 : 3.8)
                let glowRect = CGRect(x: dot.point.x - hr, y: dot.point.y - hr, width: hr * 2, height: hr * 2)
                let gradient = Gradient(colors: [Color.white.opacity(0.34 * alpha), Color.white.opacity(0)])
                ctx.fill(Path(ellipseIn: glowRect),
                         with: .radialGradient(gradient, center: dot.point, startRadius: 0, endRadius: hr))
            }
            ctx.fill(Path(ellipseIn: rect), with: .color(Color(red: 1.0, green: 0.97, blue: 0.9).opacity(alpha)))
            if showNames && (mag <= labelLimit || pick?.key == dot.info.id) {
                let t = Text(dot.info.name).font(.system(size: 11)).foregroundColor(.white.opacity(0.85 * alpha))
                ctx.draw(t, at: CGPoint(x: dot.point.x + radius + 4, y: dot.point.y), anchor: .leading)
            }
            if pick?.key == dot.info.id {
                ctx.stroke(Path(ellipseIn: rect.insetBy(dx: -7, dy: -7)), with: .color(Theme.brass), lineWidth: 1.4)
            }
        }

        // oggetto cercato
        if let t = target, let h = t.horizontal(jd: Astro.julianDate(date), lat: lat, lon: lon) {
            if let p = proj.project(az: h.az, alt: h.alt),
               p.x > 0, p.x < size.width, p.y > 0, p.y < size.height {
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 18, y: p.y - 18, width: 36, height: 36)), with: .color(Theme.brass), lineWidth: 2)
            } else {
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let dx = CGFloat(Geo.wrap180(h.az - viewAz)) * CGFloat(cos(max(-80, min(80, viewAlt)) * Astro.rad))
                let dy = -CGFloat(h.alt - viewAlt)
                let len = max(hypot(dx, dy), 0.001)
                let reach = min(size.width, size.height) * 0.36
                let tip = CGPoint(x: c.x + dx / len * reach, y: c.y + dy / len * reach)
                let ang = atan2(dy, dx)
                var arrow = Path()
                arrow.move(to: CGPoint(x: tip.x + 16 * cos(ang), y: tip.y + 16 * sin(ang)))
                arrow.addLine(to: CGPoint(x: tip.x + 12 * cos(ang + 2.4), y: tip.y + 12 * sin(ang + 2.4)))
                arrow.addLine(to: CGPoint(x: tip.x + 12 * cos(ang - 2.4), y: tip.y + 12 * sin(ang - 2.4)))
                arrow.closeSubpath()
                ctx.fill(arrow, with: .color(Theme.brass))
            }
        }

        // pianeti
        for pl in scene.planets {
            let radius = CGFloat(max(2.2, min(6.0, 3.6 - 0.35 * pl.magnitude)))
            let alpha = pl.alt < 0 ? 0.3 : 1.0
            let rect = CGRect(x: pl.point.x - radius, y: pl.point.y - radius, width: radius * 2, height: radius * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color(Color(red: 0.95, green: 0.62, blue: 0.25).opacity(alpha)))
            ctx.draw(Text("\(pl.planet.glyph) \(pl.planet.italian)").font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color(red: 1.0, green: 0.78, blue: 0.45).opacity(alpha)),
                     at: CGPoint(x: pl.point.x + radius + 4, y: pl.point.y), anchor: .leading)
            if pick?.key == pl.planet.rawValue {
                ctx.stroke(Path(ellipseIn: rect.insetBy(dx: -7, dy: -7)), with: .color(Theme.brass), lineWidth: 1.4)
            }
        }

        // Sole e Luna
        if let s = scene.sun {
            let r: CGFloat = 11
            ctx.fill(Path(ellipseIn: CGRect(x: s.point.x - r * 1.9, y: s.point.y - r * 1.9, width: r * 3.8, height: r * 3.8)), with: .color(Color.yellow.opacity(0.18)))
            ctx.fill(Path(ellipseIn: CGRect(x: s.point.x - r, y: s.point.y - r, width: r * 2, height: r * 2)), with: .color(Color(red: 1, green: 0.85, blue: 0.3)))
            ctx.draw(Text("Sole").font(.system(size: 11, weight: .semibold)).foregroundColor(.yellow), at: CGPoint(x: s.point.x, y: s.point.y + r + 10))
        }
        if let m = scene.moon {
            let r: CGFloat = 9
            ctx.fill(Path(ellipseIn: CGRect(x: m.point.x - r, y: m.point.y - r, width: r * 2, height: r * 2)), with: .color(Color(white: 0.88)))
            let st = MoonMath.state(date)
            ctx.draw(Text("Luna \(Int((st.illumination * 100).rounded()))%").font(.system(size: 11, weight: .semibold)).foregroundColor(.white),
                     at: CGPoint(x: m.point.x, y: m.point.y + r + 10))
        }
    }

    // MARK: Barre

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title).symbolRenderingMode(.hierarchical)
            }
            Picker("Orientamento", selection: $useSensors) {
                Text("Bussola").tag(true)
                Text("Manuale").tag(false)
            }
            .pickerStyle(.segmented)
            Button { showSearch = true } label: {
                Image(systemName: "magnifyingglass").font(.title2)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
    }

    private var optionsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Cosa mostrare").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
            optionRow("Nomi delle stelle", $showNames)
            optionRow("Figure delle costellazioni", $showLines)
            optionRow("Nomi delle costellazioni", $showConstNames)
            optionRow("Asterismi", $showAsterisms)
            optionRow("Via Lattea", $showMilkyWay)
            optionRow("Sfarfallio delle stelle", $twinkle)
            optionRow("Griglia equatoriale", $gridEq)
            optionRow("Griglia altazimutale", $gridAz)
            optionRow("Modalità notte (luce rossa)", $nightMode)
            artPicker
            Divider().padding(.vertical, 4)
            Button { fov = 70; showOptions = false } label: {
                Label("Vista a 70°", systemImage: "scope")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain).padding(.horizontal, 16).padding(.bottom, 8)
        }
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
            Text("Stile").font(.caption).foregroundStyle(.secondary).padding(.top, 4)
            HStack(spacing: 6) {
                styleChoice("Incisioni", 0)
                styleChoice("Hevelius", 1)
            }
            if artStyleRaw != 0 && SkyDataStore.snapshot.hip.isEmpty {
                Text("Hevelius usa il catalogo stellare scaricato: attivare il catalogo esteso.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    private func styleChoice(_ title: String, _ value: Int) -> some View {
        Button { artStyleRaw = value } label: {
            Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(artStyleRaw == value ? Theme.brass.opacity(0.9) : Color.gray.opacity(0.25),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .foregroundStyle(artStyleRaw == value ? Color.black : Color.primary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
            Text("\(Geo.number(viewAz, 0))° \(Geo.cardinal(viewAz))  ·  altezza \(Geo.number(viewAlt, 0))°  ·  campo \(Geo.number(effFov, 0))°")
                .font(.caption.monospacedDigit())
            Text(date.formatted(date: .abbreviated, time: .shortened) + (live ? " · ora reale" : (timeScale != 1 ? " · " + speedLabel : "")))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button("−1 h") { shift(-3600) }
                Button("Ora") {
                    live = true
                    timeScale = 1
                    date = Date()
                }
                Button("+1 h") { shift(3600) }
                Button { showDate = true } label: { Image(systemName: "calendar") }
                Menu {
                    ForEach(TimeSpeed.all) { sp in
                        Button(sp.label) { timeScale = sp.scale; live = false }
                    }
                    Button("Tempo reale") { timeScale = 1; live = true; date = Date() }
                } label: { Image(systemName: timeScale == 1 ? "gauge.with.dots.needle.33percent" : "gauge.with.dots.needle.67percent") }
            }
            .buttonStyle(.bordered)
            .tint(Theme.brass)
            Text(useSensors
                 ? "Tieni il telefono alzato come una finestra sul cielo: la mappa segue la bussola, il giroscopio e il tuo GPS." + (motion.hasTrueNorth ? "" : " Nord magnetico: la bussola potrebbe sbagliare di qualche grado.")
                 : "Trascina per guardarti intorno, pizzica per cambiare il campo visivo. Tocca una stella per i dettagli.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var speedLabel: String {
        TimeSpeed.all.first(where: { $0.scale == timeScale })?.label ?? ""
    }

    /// Indicazione della direzione verso l'oggetto cercato.
    private func guideChip(_ t: GoTarget) -> some View {
        let jd = Astro.julianDate(date)
        let h = t.horizontal(jd: jd, lat: lat, lon: lon)
        var text = t.name
        if let h {
            let dAz = Geo.wrap180(h.az - viewAz)
            let dAlt = h.alt - viewAlt
            let side = dAz >= 0 ? "a destra" : "a sinistra"
            let up = dAlt >= 0 ? "in alto" : "in basso"
            text += h.alt < 0 ? " · sotto l'orizzonte" : ""
            text += " · \(Int(abs(dAz).rounded()))° \(side), \(Int(abs(dAlt).rounded()))° \(up)"
        }
        return HStack(spacing: 8) {
            Image(systemName: "location.north.line.fill").foregroundStyle(Theme.brass)
            Text(text).font(.caption).lineLimit(2)
            Button { target = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private func shift(_ seconds: TimeInterval) {
        live = false
        date = date.addingTimeInterval(seconds)
    }
}
