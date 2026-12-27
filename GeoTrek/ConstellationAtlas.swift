import SwiftUI

// MARK: - Dati delle mappe (file JSON generati offline dal catalogo stellare)

struct MapStar: Decodable {
    let ra: Double
    let dec: Double
    let mag: Double
    let label: String

    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        ra = try c.decode(Double.self)
        dec = try c.decode(Double.self)
        mag = try c.decode(Double.self)
        label = try c.decode(String.self)
    }
}

struct MapName: Decodable {
    let ra: Double
    let dec: Double
    let text: String

    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        ra = try c.decode(Double.self)
        dec = try c.decode(Double.self)
        text = try c.decode(String.self)
    }
}

struct ConstellationMapData: Decodable {
    let area: Double?
    let c: [Double]
    let r: Double
    let w: Double?
    let n6: Int?
    let bm: Double?
    let bn: String?
    let bb: String?
    let s: [MapStar]
    let l: [[[Double]]]
    let b: [[[Double]]]
    let nm: [MapName]?
}

enum MapStore {
    static let modern: [String: ConstellationMapData] = load("ConstellationMaps")
    static let ancient: [String: ConstellationMapData] = load("AncientMaps")

    private static func load(_ name: String) -> [String: ConstellationMapData] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let dict = try? JSONDecoder().decode([String: ConstellationMapData].self, from: data) else { return [:] }
        return dict
    }

    /// Posizione per estensione (1 = la più grande), calcolata sulle 88 aree.
    static func areaRank(_ id: String) -> Int? {
        guard let mine = modern[id]?.area else { return nil }
        return modern.values.filter { ($0.area ?? 0) > mine }.count + 1
    }
}

// MARK: - Proiezione stereografica centrata

struct ChartProjection {
    let ra0: Double
    let dec0: Double
    let scale: Double
    let cx: Double
    let cy: Double

    init(ra0: Double, dec0: Double, fieldDeg: Double, size: CGSize) {
        self.ra0 = ra0
        self.dec0 = dec0
        let radius = min(size.width, size.height) / 2 - 8
        let half = fieldDeg * Double.pi / 360
        self.scale = radius / (2 * tan(half))
        self.cx = size.width / 2
        self.cy = size.height / 2
    }

    func point(_ ra: Double, _ dec: Double) -> CGPoint {
        let rad = Double.pi / 180
        let da = (ra - ra0) * rad
        let d = dec * rad
        let d0 = dec0 * rad
        let denom = 1 + sin(d0) * sin(d) + cos(d0) * cos(d) * cos(da)
        let k = 2 / max(denom, 0.0001)
        let x = k * cos(d) * sin(da)
        let y = k * (cos(d0) * sin(d) - sin(d0) * cos(d) * cos(da))
        return CGPoint(x: cx - x * scale, y: cy - y * scale)
    }

    /// Raggio in pixel di un cerchio di raggio angolare dato, centrato nel centro della mappa.
    func radius(_ deg: Double) -> Double {
        2 * tan(deg * Double.pi / 360) * scale
    }
}

private func wrapDeg180(_ x: Double) -> Double {
    var v = x.truncatingRemainder(dividingBy: 360)
    if v > 180 { v -= 360 }
    if v < -180 { v += 360 }
    return v
}

// MARK: - Mappa disegnata

struct ConstellationChartView: View {
    let data: ConstellationMapData
    var fieldDeg: Double
    var labelMaxMag: Double = 6.0
    var showGreek: Bool = true
    var highlightRadius: Double? = nil
    var highlightTitle: String = ""

    private let sky = Color(red: 0.03, green: 0.05, blue: 0.11)
    private let star = Color(red: 1.0, green: 0.96, blue: 0.86)

    var body: some View {
        Canvas { ctx, size in
            let p = ChartProjection(ra0: data.c[0], dec0: data.c[1], fieldDeg: fieldDeg, size: size)
            let unit = size.width / 420
            drawBounds(&ctx, p, unit)
            drawLines(&ctx, p, unit)
            drawNeighbours(&ctx, p, unit)
            drawHighlight(&ctx, p, unit)
            drawStars(&ctx, p, unit)
        }
        .aspectRatio(1, contentMode: .fit)
        .background(sky)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.brass.opacity(0.35), lineWidth: 1))
    }

    private func drawBounds(_ ctx: inout GraphicsContext, _ p: ChartProjection, _ unit: Double) {
        for ring in data.b {
            guard ring.count > 2 else { continue }
            var path = Path()
            var first = true
            for i in 0..<ring.count {
                let a = ring[i]
                let b = ring[(i + 1) % ring.count]
                let dl = wrapDeg180(b[0] - a[0])
                let steps = max(1, Int(max(abs(dl), abs(b[1] - a[1]))))
                for j in 0..<steps {
                    let t = Double(j) / Double(steps)
                    let pt = p.point(a[0] + dl * t, a[1] + (b[1] - a[1]) * t)
                    if first { path.move(to: pt); first = false } else { path.addLine(to: pt) }
                }
            }
            path.closeSubpath()
            ctx.stroke(path, with: .color(Theme.brass.opacity(0.45)), lineWidth: max(0.8, unit))
        }
    }

    private func drawLines(_ ctx: inout GraphicsContext, _ p: ChartProjection, _ unit: Double) {
        for ln in data.l where ln.count > 1 {
            var path = Path()
            for (i, v) in ln.enumerated() {
                let pt = p.point(v[0], v[1])
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            ctx.stroke(path, with: .color(Color(red: 0.42, green: 0.60, blue: 0.92).opacity(0.85)), lineWidth: max(1.2, 1.8 * unit))
        }
    }

    private func drawNeighbours(_ ctx: inout GraphicsContext, _ p: ChartProjection, _ unit: Double) {
        guard let names = data.nm else { return }
        for n in names {
            let pt = p.point(n.ra, n.dec)
            let text = Text(n.text.uppercased()).font(.system(size: max(8, 9 * unit), weight: .medium)).foregroundColor(Theme.brass.opacity(0.55))
            ctx.draw(text, at: pt)
        }
    }

    private func drawHighlight(_ ctx: inout GraphicsContext, _ p: ChartProjection, _ unit: Double) {
        guard let r = highlightRadius else { return }
        let rp = p.radius(r)
        let rect = CGRect(x: p.cx - rp, y: p.cy - rp, width: rp * 2, height: rp * 2)
        let circle = Path(ellipseIn: rect)
        ctx.fill(circle, with: .color(Theme.signal.opacity(0.10)))
        ctx.stroke(circle, with: .color(Theme.signal.opacity(0.9)), style: StrokeStyle(lineWidth: max(1.2, 1.6 * unit), dash: [6, 4]))
        if !highlightTitle.isEmpty {
            let text = Text(highlightTitle).font(.system(size: max(10, 11 * unit), weight: .semibold, design: .serif)).foregroundColor(Theme.signal)
            ctx.draw(text, at: CGPoint(x: p.cx, y: p.cy - rp - 9 * unit))
        }
    }

    private func drawStars(_ ctx: inout GraphicsContext, _ p: ChartProjection, _ unit: Double) {
        for s in data.s {
            let pt = p.point(s.ra, s.dec)
            let rr = max(1.1, (6.2 - s.mag) * 1.45 * unit)
            let dot = Path(ellipseIn: CGRect(x: pt.x - rr, y: pt.y - rr, width: rr * 2, height: rr * 2))
            ctx.fill(dot, with: .color(star))
            guard !s.label.isEmpty, s.mag <= labelMaxMag else { continue }
            let isGreek = s.label.count == 1 && (s.label.unicodeScalars.first?.value ?? 0) >= 0x370
            if isGreek && !showGreek { continue }
            let color: Color = isGreek ? star.opacity(0.55) : Theme.brass
            let text = Text(s.label).font(.system(size: max(8, 10 * unit))).foregroundColor(color)
            ctx.draw(text, at: CGPoint(x: pt.x + rr + 3, y: pt.y - 1), anchor: .leading)
        }
    }
}

// MARK: - Scheda di una costellazione

struct ConstellationDetailView: View {
    let info: ConstellationInfo
    let lat: Double
    let lon: Double
    var date: Date = Date()

    private var iauNames: [IAUName] {
        let key = IAUCatalog.key(info.latin)
        let list = IAUCatalog.all.filter { IAUCatalog.key($0.constellationLatin) == key }
        let mags = magnitudes()
        return list.sorted { a, b in
            let ma = mags[IAUCatalog.key(a.name)] ?? 99
            let mb = mags[IAUCatalog.key(b.name)] ?? 99
            if ma != mb { return ma < mb }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    private func magnitudes() -> [String: Double] {
        var out: [String: Double] = [:]
        for s in MapStore.modern[info.id]?.s ?? [] where !s.label.isEmpty {
            out[IAUCatalog.key(s.label)] = s.mag
        }
        for s in StarCatalog.all where s.constellation == info.id {
            out[IAUCatalog.key(s.name)] = s.mag
        }
        return out
    }

    var body: some View {
        let h = Astro.horizontal(ra: info.ra, dec: info.dec, jd: Astro.julianDate(date), lat: lat, lon: lon)
        let story = ConstellationStories.all[info.id]
        let map = MapStore.modern[info.id]
        let names = iauNames
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header(story)
                if let m = map { mapCard(m) }
                iauCard()
                fotoCard()
                fotoEtichetteCard()
                detailChartCard()
                dataCard(map, h.alt, story)
                if let st = story { storyCard(st) }
                deepCards()
                bayerCard()
                HistoricPlateCards(id: info.id, name: info.italian)
                starsCard(names)
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(info.italian)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ story: ConstellationStory?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(info.italian).font(.system(size: 32, weight: .semibold, design: .serif))
            Text("\(info.latin) · \(info.id)").font(.subheadline).foregroundStyle(Theme.brass)
            if let st = story {
                Text(st.origin).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func mapCard(_ m: ConstellationMapData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Mappa").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ConstellationChartView(data: m, fieldDeg: m.r * 1.08, labelMaxMag: 6.0)
            Text("Nord in alto, est a sinistra, come nel cielo. Linea dorata: confine ufficiale IAU. Linee azzurre: figura. I punti sono le stelle fino alla magnitudine 6; più grande è il punto, più brillante è la stella. Compaiono i nomi propri o, per le stelle più luminose, la lettera greca.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func dataCard(_ map: ConstellationMapData?, _ alt: Double, _ story: ConstellationStory?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Dati").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if let a = map?.area {
                let rank = MapStore.areaRank(info.id).map { " (\($0)ª su 88)" } ?? ""
                LabeledContent("Estensione", value: "\(Geo.number(a, 1)) gradi quadrati" + rank)
            }
            if let n = map?.n6 {
                LabeledContent("Stelle fino a mag 6", value: "\(n)")
            }
            if let name = map?.bn, let mag = map?.bm {
                let bayer = (map?.bb ?? "").isEmpty ? "" : " (\(map?.bb ?? ""))"
                LabeledContent("Stella più brillante", value: "\(name)\(bayer), mag \(Geo.number(mag, 2))")
            }
            if let st = story {
                LabeledContent("Epoca", value: st.era.title)
            }
            if ConstellationStories.zodiac.contains(info.id) {
                LabeledContent("Eclittica", value: "Attraversata dal Sole")
            }
            LabeledContent("Centro", value: "\(raString(info.ra)), \(decString(info.dec))")
            LabeledContent("Altezza ora (centro)", value: Geo.degMin(alt))
            Text(alt > 0 ? "In questo momento il centro è sopra l'orizzonte." : "In questo momento il centro è sotto l'orizzonte.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .card()
    }

    private func storyCard(_ st: ConstellationStory) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Storia e mito").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(st.story).font(.body)
            Divider().overlay(Color.white.opacity(0.08))
            Text("Da osservare").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(st.sky).font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    @ViewBuilder
    private func deepCards() -> some View {
        if let lg = ConstellationLongData.all[info.id] {
            deepCard("Mito", lg.myth)
            deepCard("Storia della costellazione", lg.history)
            deepCard("Letteratura e arte", lg.lit)
            deepCard("Astronomia", lg.science)
            if !lg.objects.isEmpty { objectsCard(lg.objects) }
        } else if let dp = ConstellationDeepData.all[info.id] {
            deepCard("Storia della costellazione", dp.history)
            deepCard("Astronomia", dp.science)
            deepCard("Letteratura e arte", dp.lit)
        }
    }

    private func objectsCard(_ objs: [LongObject]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Oggetti da osservare").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(objs) { o in
                VStack(alignment: .leading, spacing: 6) {
                    Text(o.name).font(.headline)
                    Text(o.kind).font(.caption).foregroundStyle(Theme.brass)
                    if !o.wiki.isEmpty { ObjectPhotoView(wiki: o.wiki) }
                    Text(o.text).font(.body)
                }
                if o.id != objs.last?.id { Divider() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func deepCard(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(text).font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    @ViewBuilder
    private func iauCard() -> some View {
        let parts: [(String, String)] = info.id == "Ser"
            ? [("iau_Ser", info.italian + " · Caput (la testa)"), ("iau_Ser2", info.italian + " · Cauda (la coda)")]
            : [("iau_" + info.id, info.italian)]
        let present = parts.filter { ConstellationArt.iau($0.0) != nil }
        if !present.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Carta ufficiale IAU").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(present, id: \.0) { part in
                    if let img = ConstellationArt.iau(part.0) {
                        ZoomableThumbnail(image: img, title: part.1, dark: false, ui: ConstellationArt.uiImage(part.0))
                    }
                }
                Text("Carta della costellazione con i confini ufficiali IAU (tratteggiati; l'interno è in bianco), le figure in verde, le coordinate e le stelle fino alla magnitudine 6 circa, con i simboli per ammassi, nebulose e galassie. Toccare per ingrandire. Credito: IAU e Sky & Telescope (Roger Sinnott, Rick Fienberg); figure di Alan MacRobert. Licenza Creative Commons Attribuzione 4.0 (CC BY 4.0). Carte distribuite da NSF NOIRLab (progetto 88 Constellations).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    @ViewBuilder
    private func fotoCard() -> some View {
        let parts: [(String, String)] = info.id == "Ser"
            ? [("foto_Ser", info.italian + " · Caput (la testa)"), ("foto_Ser2", info.italian + " · Cauda (la coda)")]
            : [("foto_" + info.id, info.italian)]
        let present = parts.filter { ConstellationArt.foto($0.0) != nil }
        if !present.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Fotografia del cielo").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(present, id: \.0) { part in
                    if let img = ConstellationArt.foto(part.0) {
                        ZoomableThumbnail(image: img, title: part.1, dark: true, ui: ConstellationArt.uiImage(part.0))
                    }
                }
                Text("Il cielo della costellazione come appare in una fotografia a grande campo. Toccare per ingrandire. Credito: E. Slawik/NOIRLab/NSF/AURA/M. Zamani, licenza Creative Commons Attribuzione 4.0 (CC BY 4.0), dal progetto 88 Constellations di NSF NOIRLab.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    @ViewBuilder
    private func fotoEtichetteCard() -> some View {
        let parts: [(String, String)] = info.id == "Ser"
            ? [("fotoe_Ser", info.italian + " · Caput (la testa)"), ("fotoe_Ser2", info.italian + " · Cauda (la coda)")]
            : [("fotoe_" + info.id, info.italian)]
        let present = parts.filter { ConstellationArt.foto($0.0) != nil }
        if !present.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Fotografia con confini e figure").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(present, id: \.0) { part in
                    if let img = ConstellationArt.foto(part.0) {
                        ZoomableThumbnail(image: img, title: part.1 + " · etichette", dark: true, ui: ConstellationArt.uiImage(part.0))
                    }
                }
                Text("La stessa fotografia con i nomi delle costellazioni, i confini IAU (grigi) e le figure (verdi). Toccare per ingrandire. Fotografia: E. Slawik/NOIRLab/NSF/AURA/M. Zamani; annotazioni: IAU e Sky & Telescope. Licenza Creative Commons Attribuzione 4.0 (CC BY 4.0).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    @ViewBuilder
    private func detailChartCard() -> some View {
        if let img = ConstellationArt.guida(info.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Carta dettagliata").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ZoomableThumbnail(image: img, title: info.italian, dark: false, ui: ConstellationArt.uiImage("guida_" + info.id))
                Text("Porzione della carta con stelle doppie (sigle blu), variabili (rosse) ed entrambe (fucsia), fino alla magnitudine 7. Toccare per ingrandire. Roberto Mura, «Guida alle costellazioni – Carte delle stelle doppie e variabili» (2019), licenza CC BY-SA 4.0; ritaglio dal volume originale.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    @ViewBuilder
    private func bayerCard() -> some View {
        if let img = ConstellationArt.bayer(info.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tavola di Bayer").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ZoomableThumbnail(image: img, title: "Bayer · " + info.italian, dark: false, ui: ConstellationArt.uiImage("bayer_" + info.id))
                Text("Johann Bayer, Uranometria (Augusta, 1603; alcune tavole dall'edizione del 1624). Le lettere greche indicano le stelle: è l'origine delle designazioni ancora usate oggi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    @ViewBuilder
    private func starsCard(_ names: [IAUName]) -> some View {
        if !names.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Stelle con nome proprio (elenco IAU): \(names.count)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(names) { n in
                    NavigationLink {
                        IAUNameDetailView(entry: n, lat: lat, lon: lon)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(n.name)
                                Text(n.designation).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(n.origin).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Color.white.opacity(0.08))
                }
            }
            .card()
        }
    }
}

// MARK: - Immagine ingrandibile

/// Miniatura che si apre a tutto schermo, con zoom a pizzico.
struct ZoomableThumbnail: View {
    let image: Image
    let title: String
    var dark: Bool
    var ui: UIImage? = nil

    var body: some View {
        NavigationLink {
            ZoomableImageView(image: image, title: title, dark: dark, ui: ui)
        } label: {
            image.resizable().scaledToFit()
                .frame(maxWidth: .infinity)
                .padding(dark ? 10 : 0)
                .background(dark ? Color(red: 0.03, green: 0.05, blue: 0.11) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption)
                        .padding(7)
                        .background(.ultraThinMaterial, in: Circle())
                        .padding(8)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), immagine")
        .accessibilityHint("Tocca due volte per ingrandire")
    }
}

struct ZoomableImageView: View {
    let image: Image
    let title: String
    var dark: Bool = false
    var ui: UIImage? = nil
    @State private var zoom: CGFloat = 1
    @State private var base: CGFloat = 1

    var body: some View {
        if let ui {
            ZoomScrollView(image: ui, background: dark ? UIColor(red: 0.03, green: 0.05, blue: 0.11, alpha: 1) : .white)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        } else {
            swiftUIZoom
        }
    }

    private var swiftUIZoom: some View {
        GeometryReader { geo in
            ScrollView([.horizontal, .vertical]) {
                image.resizable().scaledToFit()
                    .frame(width: geo.size.width * zoom, height: geo.size.height * zoom)
                    .onTapGesture(count: 2) {
                        withAnimation {
                            zoom = zoom > 1.5 ? 1 : 4
                            base = zoom
                        }
                    }
            }
            .gesture(
                MagnifyGesture()
                    .onChanged { v in zoom = min(12, max(1, base * v.magnification)) }
                    .onEnded { _ in base = zoom }
            )
        }
        .background((dark ? Color(red: 0.03, green: 0.05, blue: 0.11) : Color.white).ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
