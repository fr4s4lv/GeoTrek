import SwiftUI
import UIKit

// MARK: - Mappa piana a tasselli (UIKit)

/// Mappa equirettangolare della Luna con zoom continuo. Sotto c'è l'immagine a colori; sopra, quando serve,
/// i tasselli ad altissima definizione del mosaico LRO. I nomi sono disposti a ogni movimento, quindi
/// seguono sempre la mappa.
final class MoonFlatMapView: UIView, UIScrollViewDelegate {
    static let W: CGFloat = 2048
    static let H: CGFloat = 1024
    private let kmPerDegree = 30.32          // 2π · 1737,4 km / 360

    private let scroll = UIScrollView()
    private let content = UIView(frame: CGRect(x: 0, y: 0, width: MoonFlatMapView.W, height: MoonFlatMapView.H))
    private let baseLayer = CALayer()
    private let tileHost = CALayer()
    private let labels = MoonLabelLayer()
    private let gridShape = CAShapeLayer()
    private let scaleShape = CAShapeLayer()
    private let scaleLabel = UILabel()
    private var gridLabels: [UILabel] = []

    private var tiles: [String: CALayer] = [:]
    private var tileLoaded: Set<String> = []
    private var didFit = false
    private var lastReport = ""

    var onSelect: ((MoonFeature) -> Void)?
    var onView: ((Double, Double, Double) -> Void)?

    var showNames = true { didSet { if oldValue != showNames { refresh() } } }
    var showGrid = false { didSet { if oldValue != showGrid { refresh() } } }
    var useTiles = true {
        didSet {
            if oldValue != useTiles {
                if !useTiles { removeAllTiles() }
                refresh()
            }
        }
    }

    private var minZoom: CGFloat { max(0.05, bounds.width / Self.W) }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        scroll.delegate = self
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.bouncesZoom = true
        scroll.decelerationRate = .fast
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.maximumZoomScale = 26
        scroll.addSubview(content)
        addSubview(scroll)

        baseLayer.frame = content.bounds
        baseLayer.magnificationFilter = .linear
        baseLayer.minificationFilter = .trilinear
        baseLayer.contentsGravity = .resize
        content.layer.addSublayer(baseLayer)
        tileHost.frame = content.bounds
        content.layer.addSublayer(tileHost)

        labels.frame = bounds
        labels.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        gridShape.fillColor = nil
        gridShape.strokeColor = UIColor.white.withAlphaComponent(0.28).cgColor
        gridShape.lineWidth = 0.6
        scaleShape.fillColor = nil
        scaleShape.strokeColor = UIColor.white.cgColor
        scaleShape.lineWidth = 1.6
        scaleShape.shadowColor = UIColor.black.cgColor
        scaleShape.shadowOpacity = 0.9
        scaleShape.shadowRadius = 1.5
        scaleShape.shadowOffset = .zero
        scaleLabel.font = MoonLabelStyle.font(11, weight: .medium, italic: false)
        scaleLabel.textColor = .white
        scaleLabel.layer.shadowColor = UIColor.black.cgColor
        scaleLabel.layer.shadowOpacity = 0.9
        scaleLabel.layer.shadowRadius = 1.5
        scaleLabel.layer.shadowOffset = .zero
        let overlayHost = UIView()
        overlayHost.isUserInteractionEnabled = false
        overlayHost.frame = bounds
        overlayHost.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlayHost.layer.addSublayer(gridShape)
        overlayHost.layer.addSublayer(scaleShape)
        overlayHost.addSubview(labels)
        overlayHost.addSubview(scaleLabel)
        addSubview(overlayHost)

        let double = UITapGestureRecognizer(target: self, action: #selector(doubleTapped(_:)))
        double.numberOfTapsRequired = 2
        addGestureRecognizer(double)
        let single = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        single.require(toFail: double)
        addGestureRecognizer(single)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilizzato") }

    // MARK: Layout e zoom

    override func layoutSubviews() {
        super.layoutSubviews()
        scroll.frame = bounds
        guard bounds.width > 0 else { return }
        let oldMin = scroll.minimumZoomScale
        scroll.minimumZoomScale = minZoom
        if !didFit || abs(oldMin - minZoom) > 0.0001 && scroll.zoomScale <= oldMin + 0.0001 {
            scroll.zoomScale = minZoom
            didFit = true
        }
        centerContent()
        if scroll.zoomScale <= minZoom + 0.0001 {
            scroll.contentOffset = CGPoint(x: -scroll.contentInset.left, y: -scroll.contentInset.top)
        }
        refresh()
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { content }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerContent()
        refresh()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { refresh() }

    private func centerContent() {
        let cw = Self.W * scroll.zoomScale
        let ch = Self.H * scroll.zoomScale
        let ix = max(0, (scroll.bounds.width - cw) / 2)
        let iy = max(0, (scroll.bounds.height - ch) / 2)
        let inset = UIEdgeInsets(top: iy, left: ix, bottom: iy, right: ix)
        if scroll.contentInset != inset { scroll.contentInset = inset }
    }

    // MARK: Immagine di base

    private var baseIdentity: ObjectIdentifier?

    func setBase(_ image: UIImage?) {
        guard let image else { return }
        let id = ObjectIdentifier(image)
        if id == baseIdentity { return }
        baseIdentity = id
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        baseLayer.contents = image.cgImage
        CATransaction.commit()
    }

    // MARK: Spostamenti

    func resetView() {
        scroll.setZoomScale(minZoom, animated: true)
    }

    func focus(_ f: MoonFeature) {
        layoutIfNeeded()
        var zs: CGFloat
        if f.kind == .landing || f.size <= 0 {
            zs = minZoom * 7
        } else {
            let wantPt: Double = f.kind == .mare ? 220 : 80
            let degPerPt = f.size / kmPerDegree / wantPt
            zs = CGFloat(180 / (Double(Self.H) * degPerPt))
        }
        zs = min(scroll.maximumZoomScale, max(minZoom * 2.5, zs))
        scroll.setZoomScale(zs, animated: false)
        centerContent()
        let cx = CGFloat((f.lon + 180) / 360) * Self.W * zs
        let cy = CGFloat((90 - f.lat) / 180) * Self.H * zs
        let off = CGPoint(x: cx - bounds.width / 2, y: cy - bounds.height / 2)
        scroll.setContentOffset(clamped(off), animated: false)
        refresh()
    }

    private func clamped(_ p: CGPoint) -> CGPoint {
        let inset = scroll.contentInset
        let cs = scroll.contentSize
        let minX = -inset.left, maxX = cs.width - bounds.width + inset.right
        let minY = -inset.top, maxY = cs.height - bounds.height + inset.bottom
        return CGPoint(x: min(max(p.x, minX), max(minX, maxX)), y: min(max(p.y, minY), max(minY, maxY)))
    }

    @objc private func doubleTapped(_ g: UITapGestureRecognizer) {
        let zs = scroll.zoomScale
        let target: CGFloat = zs > minZoom * 3 ? minZoom : min(scroll.maximumZoomScale, zs * 4)
        let p = g.location(in: content)
        let w = bounds.width / target, h = bounds.height / target
        scroll.zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        guard showNames else { return }
        if let f = labels.feature(at: g.location(in: self)) { onSelect?(f) }
    }

    // MARK: Aggiornamento

    private func refresh() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        updateTiles()
        updateLabels()
        updateGrid()
        updateScale()
        reportView()
    }

    private var offset: CGPoint { scroll.contentOffset }

    private func degreesPerPoint() -> Double { 180 / (Double(Self.H) * Double(scroll.zoomScale)) }

    // Tasselli

    private func removeAllTiles() {
        for (_, l) in tiles { l.removeFromSuperlayer() }
        tiles.removeAll()
        tileLoaded.removeAll()
    }

    private func updateTiles() {
        guard useTiles else { return }
        let zs = scroll.zoomScale
        let screenScale = max(1, window?.screen.scale ?? traitCollection.displayScale)
        let ppd = Double(zs) * Double(Self.W) / 360 * Double(screenScale)
        var z = Int(ceil(log2(max(ppd, 1) * 180 / 256 * 0.85)))
        z = max(0, min(MoonTileSource.maxZoom, z))

        let vis = CGRect(x: offset.x / zs, y: offset.y / zs, width: bounds.width / zs, height: bounds.height / zs)
            .intersection(content.bounds)
        guard !vis.isNull, vis.width > 0, vis.height > 0 else { return }

        let cols = MoonTileSource.cols(z), rows = MoonTileSource.rows(z)
        let tw = Self.W / CGFloat(cols), th = Self.H / CGFloat(rows)
        let x0 = max(0, Int(floor(vis.minX / tw))), x1 = min(cols - 1, Int(ceil(vis.maxX / tw)) - 1)
        let y0 = max(0, Int(floor(vis.minY / th))), y1 = min(rows - 1, Int(ceil(vis.maxY / th)) - 1)
        guard x0 <= x1, y0 <= y1 else { return }

        var needed: [(x: Int, y: Int, d: CGFloat)] = []
        let mid = CGPoint(x: vis.midX, y: vis.midY)
        for y in y0...y1 {
            for x in x0...x1 {
                let c = CGPoint(x: (CGFloat(x) + 0.5) * tw, y: (CGFloat(y) + 0.5) * th)
                needed.append((x, y, hypot(c.x - mid.x, c.y - mid.y)))
            }
        }
        needed.sort { $0.d < $1.d }
        if needed.count > 90 { needed = Array(needed.prefix(90)) }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var currentKeys = Set<String>()
        var pending = 0
        for n in needed {
            let key = "\(z)/\(n.x)/\(n.y)"
            currentKeys.insert(key)
            if tiles[key] == nil {
                let layer = CALayer()
                layer.frame = CGRect(x: CGFloat(n.x) * tw, y: CGFloat(n.y) * th, width: tw, height: th)
                layer.magnificationFilter = .linear
                layer.minificationFilter = .trilinear
                layer.zPosition = CGFloat(z)
                layer.contentsGravity = .resize
                tileHost.addSublayer(layer)
                tiles[key] = layer
                if let img = MoonTileCache.shared.cached(z, n.x, n.y) {
                    layer.contents = img.cgImage
                    tileLoaded.insert(key)
                } else {
                    applyAncestor(to: layer, z: z, x: n.x, y: n.y)
                    request(z: z, x: n.x, y: n.y, key: key)
                }
            } else if !tileLoaded.contains(key) {
                if let layer = tiles[key], layer.contents == nil {
                    applyAncestor(to: layer, z: z, x: n.x, y: n.y)
                }
                // se il livello non esiste sul server resta l'ingrandimento del livello inferiore
                if !MoonTileCache.shared.isMissing(z, n.x, n.y) { pending += 1 }
            }
        }
        pruneTiles(currentZ: z, keep: currentKeys, vis: vis, pending: pending > 0)
        CATransaction.commit()
    }

    private func applyAncestor(to layer: CALayer, z: Int, x: Int, y: Int) {
        guard z > 0 else { return }
        for dz in 1...min(5, z) {
            let az = z - dz, ax = x >> dz, ay = y >> dz
            if let img = MoonTileCache.shared.cached(az, ax, ay) {
                let n = CGFloat(1 << dz)
                let sx = CGFloat(x - (ax << dz)) / n
                let sy = CGFloat(y - (ay << dz)) / n
                layer.contents = img.cgImage
                layer.contentsRect = CGRect(x: sx, y: sy, width: 1 / n, height: 1 / n)
                return
            }
        }
    }

    private func request(z: Int, x: Int, y: Int, key: String) {
        MoonTileCache.shared.load(z, x, y) { [weak self] image in
            guard let self else { return }
            if let image, let layer = self.tiles[key] {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                layer.contentsRect = CGRect(x: 0, y: 0, width: 1, height: 1)
                layer.contents = image.cgImage
                CATransaction.commit()
                self.tileLoaded.insert(key)
                self.refresh()
            } else if image == nil, self.tiles[key] != nil {
                // livello assente: si prova il livello inferiore per averne almeno l'ingrandimento
                let parts = key.split(separator: "/").compactMap { Int($0) }
                if parts.count == 3, parts[0] > 0 {
                    let pz = parts[0] - 1, px = parts[1] >> 1, py = parts[2] >> 1
                    MoonTileCache.shared.load(pz, px, py) { [weak self] _ in self?.refresh() }
                }
            }
        }
    }

    private func pruneTiles(currentZ: Int, keep: Set<String>, vis: CGRect, pending: Bool) {
        let margin = max(vis.width, vis.height)
        let area = vis.insetBy(dx: -margin, dy: -margin)
        for (key, layer) in tiles {
            let z = Int(key.split(separator: "/").first ?? "") ?? 0
            if keep.contains(key) { continue }
            if z == currentZ {
                if !area.intersects(layer.frame) { drop(key) }
            } else if !pending || !vis.intersects(layer.frame) || abs(z - currentZ) > 2 {
                drop(key)
            }
        }
    }

    private func drop(_ key: String) {
        tiles[key]?.removeFromSuperlayer()
        tiles[key] = nil
        tileLoaded.remove(key)
    }

    // Nomi

    private func updateLabels() {
        labels.isHidden = !showNames
        guard showNames else { return }
        let zs = scroll.zoomScale
        let off = offset
        let ptPerKm = 1 / (kmPerDegree * degreesPerPoint())
        var cands: [MoonLabelCandidate] = []
        cands.reserveCapacity(220)
        let b = bounds.insetBy(dx: -70, dy: -40)
        for f in MoonCatalog.mapOrder {
            let sx = CGFloat((f.lon + 180) / 360) * Self.W * zs - off.x
            let sy = CGFloat((90 - f.lat) / 180) * Self.H * zs - off.y
            guard b.contains(CGPoint(x: sx, y: sy)) else { continue }
            cands.append(MoonLabelCandidate(feature: f, point: CGPoint(x: sx, y: sy),
                                            sizePt: CGFloat(f.size * ptPerKm), alpha: 1))
        }
        labels.update(cands, relativeZoom: zs / minZoom, missionZoom: 2.4)
    }

    // Reticolo

    private func gridStep() -> Double {
        let dpp = degreesPerPoint()
        for s in [90.0, 45, 30, 15, 10, 5, 2, 1, 0.5, 0.2, 0.1, 0.05] where s / dpp >= 80 { return s }
        return 0.05
    }

    private func updateGrid() {
        gridShape.isHidden = !showGrid
        for l in gridLabels { l.isHidden = true }
        guard showGrid else { return }
        let step = gridStep()
        let zs = scroll.zoomScale
        let off = offset
        let path = UIBezierPath()
        var used = 0
        func label(_ text: String, at p: CGPoint, anchorRight: Bool) {
            if used >= 40 { return }
            if gridLabels.count <= used {
                let l = UILabel()
                l.font = MoonLabelStyle.font(10, weight: .regular, italic: false)
                l.textColor = UIColor.white.withAlphaComponent(0.85)
                l.layer.shadowColor = UIColor.black.cgColor
                l.layer.shadowOpacity = 0.9
                l.layer.shadowRadius = 1.4
                l.layer.shadowOffset = .zero
                labels.superview?.addSubview(l)
                gridLabels.append(l)
            }
            let l = gridLabels[used]
            used += 1
            l.text = text
            l.sizeToFit()
            l.isHidden = false
            l.frame.origin = anchorRight ? CGPoint(x: p.x + 3, y: p.y - l.frame.height - 1) : CGPoint(x: p.x - l.frame.width / 2, y: p.y + 2)
        }
        func fmt(_ v: Double, _ pos: String, _ neg: String) -> String {
            let a = abs(v)
            let t = a == a.rounded() ? String(Int(a)) : String(format: "%.1f", a)
            return "\(t)°" + (v >= 0 ? pos : neg)
        }
        // meridiani
        var lon = (-180 / step).rounded(.up) * step
        while lon <= 180 {
            let x = CGFloat((lon + 180) / 360) * Self.W * zs - off.x
            if x >= -2, x <= bounds.width + 2 {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: bounds.height))
                label(fmt(lon, "E", "O"), at: CGPoint(x: x, y: 2), anchorRight: false)
            }
            lon += step
        }
        var lat = (-90 / step).rounded(.up) * step
        while lat <= 90 {
            let y = CGFloat((90 - lat) / 180) * Self.H * zs - off.y
            if y >= -2, y <= bounds.height + 2 {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: bounds.width, y: y))
                label(fmt(lat, "N", "S"), at: CGPoint(x: 2, y: y), anchorRight: true)
            }
            lat += step
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gridShape.path = path.cgPath
        CATransaction.commit()
    }

    // Scala

    private func updateScale() {
        let ptPerKm = 1 / (kmPerDegree * degreesPerPoint())
        let target = 90 / ptPerKm
        let p10 = pow(10, floor(log10(target)))
        let m = target / p10
        let nice = (m >= 5 ? 5 : (m >= 2 ? 2 : 1)) * p10
        let len = CGFloat(nice * ptPerKm)
        let x0: CGFloat = 16, y0 = bounds.height - 22
        let path = UIBezierPath()
        path.move(to: CGPoint(x: x0, y: y0 - 5)); path.addLine(to: CGPoint(x: x0, y: y0))
        path.addLine(to: CGPoint(x: x0 + len, y: y0)); path.addLine(to: CGPoint(x: x0 + len, y: y0 - 5))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scaleShape.path = path.cgPath
        CATransaction.commit()
        scaleLabel.text = nice >= 1 ? "\(Int(nice)) km" : "\(Int((nice * 1000).rounded())) m"
        scaleLabel.sizeToFit()
        scaleLabel.frame.origin = CGPoint(x: x0, y: y0 - 6 - scaleLabel.frame.height)
    }

    // Informazioni per l'interfaccia

    private func reportView() {
        guard let cb = onView else { return }
        let zs = scroll.zoomScale
        let cx = (offset.x + bounds.width / 2) / zs
        let cy = (offset.y + bounds.height / 2) / zs
        let lon = min(180, max(-180, Double(cx / Self.W) * 360 - 180))
        let lat = min(90, max(-90, 90 - Double(cy / Self.H) * 180))
        let rel = Double(zs / minZoom)
        let key = String(format: "%.1f|%.1f|%.1f", lat, lon, rel)
        if key == lastReport { return }
        lastReport = key
        DispatchQueue.main.async { cb(lat, lon, rel) }
    }
}

// MARK: - Ponte per SwiftUI

struct MoonFlatMapRepresentable: UIViewRepresentable {
    let baseImage: UIImage?
    let showNames: Bool
    let showGrid: Bool
    let useTiles: Bool
    @Binding var focus: MoonFeature?
    let resetToken: Int
    let onSelect: (MoonFeature) -> Void
    let onView: (Double, Double, Double) -> Void

    final class Coordinator {
        var lastReset = 0
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MoonFlatMapView {
        let v = MoonFlatMapView(frame: .zero)
        v.onSelect = onSelect
        v.onView = onView
        context.coordinator.lastReset = resetToken
        return v
    }

    func updateUIView(_ v: MoonFlatMapView, context: Context) {
        v.onSelect = onSelect
        v.onView = onView
        v.setBase(baseImage)
        v.showNames = showNames
        v.showGrid = showGrid
        v.useTiles = useTiles
        if context.coordinator.lastReset != resetToken {
            context.coordinator.lastReset = resetToken
            v.resetView()
        }
        if let f = focus {
            v.focus(f)
            DispatchQueue.main.async { focus = nil }
        }
    }
}

// MARK: - Schermata della mappa piana

struct FlatMoonMap: View {
    @EnvironmentObject private var store: MoonTextureStore
    @Binding var focus: MoonFeature?
    @AppStorage("moon.flat.tiles") private var useTiles = true
    @State private var showNames = true
    @State private var showGrid = false
    @State private var selected: MoonFeature?
    @State private var resetToken = 0
    @State private var lat = 0.0
    @State private var lon = 0.0
    @State private var rel = 1.0

    var body: some View {
        VStack(spacing: 6) {
            MoonFlatMapRepresentable(baseImage: store.displayImage,
                                     showNames: showNames, showGrid: showGrid, useTiles: useTiles,
                                     focus: $focus, resetToken: resetToken,
                                     onSelect: { selected = $0 },
                                     onView: { la, lo, r in lat = la; lon = lo; rel = r })
                .frame(minHeight: 300)
                .background(Color.black)

            HStack {
                Text("\(Geo.number(abs(lat), 1))°\(lat >= 0 ? "N" : "S")  \(Geo.number(abs(lon), 1))°\(lon >= 0 ? "E" : "O")  ·  \(Geo.number(rel, 1))×")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Vista intera") { resetToken += 1 }
                    .font(.footnote)
            }
            .padding(.horizontal)

            HStack(spacing: 8) {
                Toggle("Nomi", isOn: $showNames).toggleStyle(.button)
                Toggle("Reticolo", isOn: $showGrid).toggleStyle(.button)
                Toggle("Dettaglio NASA", isOn: $useTiles).toggleStyle(.button)
                Spacer()
            }
            .font(.footnote)
            .tint(Theme.brass)
            .padding(.horizontal)

            Text(useTiles
                 ? "Pizzica per ingrandire (fino a circa 100 metri per pixel, serve Internet; le zone viste restano salvate), trascina per spostare, tocca due volte per avvicinare. I nomi compaiono quando il rilievo è abbastanza grande. Il bordo sinistro è il lato ovest."
                 : "Immagine a colori NASA. Pizzica per ingrandire, trascina per spostare. Attivare «Dettaglio NASA» per le foto ad alta risoluzione.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .padding(.bottom, 4)
        }
        .sheet(item: $selected) { f in
            MoonFeatureSheet(feature: f) { selected = nil }
                .presentationDetents([.medium, .large])
        }
    }
}
