import SwiftUI
import UIKit
import Metal
import QuartzCore

// MARK: - Programma grafico (Metal)

/// Disegna la sfera pixel per pixel: per ogni punto dello schermo calcola latitudine e longitudine sulla Luna e
/// legge il colore dall'immagine. Così la definizione dipende solo dallo schermo e dall'immagine, non da una
/// bitmap intermedia a bassa risoluzione.
private let moonShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct VOut { float4 pos [[position]]; };

struct U {
    float2 center;
    float radius;
    float lat0;
    float lon0;
    float lit;
    float lx;
    float ly;
    float lz;
    float gain;
    float dFlag;
    float dLonC;
    float dLonSpan;
    float dLatN;
    float dLatSpan;
    float dFade;
};

constant float PI = 3.14159265358979;

vertex VOut moon_vs(uint vid [[vertex_id]]) {
    float2 p = float2(float((vid << 1) & 2), float(vid & 2));
    VOut o;
    o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

float2 uv_at(float2 p, constant U &u, thread float &zOut, thread float &r2Out) {
    float2 d = (p - u.center) / u.radius;
    float x = d.x;
    float y = -d.y;
    float r2raw = x * x + y * y;
    float r2 = min(r2raw, 0.99999);
    float z = sqrt(1.0 - r2);
    float sl0 = sin(u.lat0);
    float cl0 = cos(u.lat0);
    float sinLat = clamp(y * cl0 + z * sl0, -1.0, 1.0);
    float lat = asin(sinLat);
    float lon = u.lon0 + atan2(x, z * cl0 - y * sl0);
    zOut = z;
    r2Out = r2raw;
    return float2(lon / (2.0 * PI) + 0.5, 0.5 - lat / PI);
}

fragment float4 moon_fs(VOut in [[stage_in]],
                        constant U &u [[buffer(0)]],
                        texture2d<float> tex [[texture(0)]],
                        texture2d<float> detail [[texture(1)]],
                        sampler smp [[sampler(0)]]) {
    float2 p = in.pos.xy;
    float z, r2, zt, rt;
    float2 uv = uv_at(p, u, z, r2);
    if (r2 >= 1.0) { return float4(0.0, 0.0, 0.0, 1.0); }
    float2 uvx = uv_at(p + float2(1.0, 0.0), u, zt, rt);
    float2 uvy = uv_at(p + float2(0.0, 1.0), u, zt, rt);
    float2 gx = uvx - uv;
    float2 gy = uvy - uv;
    gx.x -= round(gx.x);
    gy.x -= round(gy.x);
    float3 c = tex.sample(smp, uv, gradient2d(gx, gy)).rgb;

    if (u.dFlag > 0.5) {
        float lonr = (uv.x - 0.5) * 2.0 * PI;
        float latr = (0.5 - uv.y) * PI;
        float dl = lonr - u.dLonC;
        dl -= 2.0 * PI * round(dl / (2.0 * PI));
        float du = dl / u.dLonSpan + 0.5;
        float dv = (u.dLatN - latr) / u.dLatSpan;
        if (du > 0.0 && du < 1.0 && dv > 0.0 && dv < 1.0) {
            float2 kx = float2(2.0 * PI / u.dLonSpan, PI / u.dLatSpan);
            float4 d = detail.sample(smp, float2(du, dv), gradient2d(gx * kx, gy * kx));
            float e = min(min(du, 1.0 - du), min(dv, 1.0 - dv));
            float fade = clamp(e * u.dFade, 0.0, 1.0) * d.g;
            float g = d.r / max(d.g, 0.001);
            c = mix(c, float3(g), fade);
        }
    }

    float l;
    if (u.lit < 0.5) {
        l = 0.82 + 0.18 * z;
    } else {
        float x = (p.x - u.center.x) / u.radius;
        float y = -(p.y - u.center.y) / u.radius;
        float ndotl = x * u.lx + y * u.ly + z * u.lz;
        if (ndotl > 0.0) {
            float lam = 2.0 * ndotl / (ndotl + max(z, 0.0001));
            l = max(0.05, lam * min(1.0, ndotl / 0.06));
        } else {
            l = 0.05;
        }
    }
    float a = clamp((1.0 - sqrt(r2)) * u.radius, 0.0, 1.0);
    return float4(clamp(c * l * u.gain, 0.0, 1.0) * a, 1.0);
}
"""

struct MoonUniforms {
    var center = SIMD2<Float>(0, 0)
    var radius: Float = 1
    var lat0: Float = 0
    var lon0: Float = 0
    var lit: Float = 0
    var lx: Float = 0
    var ly: Float = 0
    var lz: Float = 1
    var gain: Float = 1.28
    var dFlag: Float = 0
    var dLonC: Float = 0
    var dLonSpan: Float = 1
    var dLatN: Float = 0
    var dLatSpan: Float = 1
    var dFade: Float = 25
}

// MARK: - Vista del globo

final class MoonGlobeUIView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    private let device = MTLCreateSystemDefaultDevice()
    private var queue: MTLCommandQueue?
    private var pipeline: MTLRenderPipelineState?
    private var sampler: MTLSamplerState?
    private var texture: MTLTexture?
    private var textureIdentity: ObjectIdentifier?
    private var baseWidth = 4096.0

    // Dettaglio: finestra di tasselli NASA composta in una seconda immagine (grigio + maschera)
    private struct DetailWindow {
        var z: Int, col0: Int, row0: Int, nc: Int, nr: Int
        var lonC: Double { (Double(col0) + Double(nc) / 2) * 180 / Double(1 << z) - 180 }     // gradi
        var lonSpan: Double { Double(nc) * 180 / Double(1 << z) }
        var latN: Double { 90 - Double(row0) * 180 / Double(1 << z) }
        var latSpan: Double { Double(nr) * 180 / Double(1 << z) }
    }
    private var detailTexture: MTLTexture?
    private var dummyDetail: MTLTexture?
    private var detailWindow: DetailWindow?
    private var detailBuilding: DetailWindow?
    private var detailGen = 0
    private var detailForce = false
    private var detailWork: DispatchWorkItem?
    private let labels = MoonLabelLayer()
    private let problem = UILabel()

    // Stato della vista
    private(set) var lat = 0.0
    private(set) var lon = 0.0
    private(set) var zoom = 1.0
    static let maxZoom = 14.0
    var phase: Double? { didSet { render() } }
    var showNames = true { didSet { labels.isHidden = !showNames; render() } }

    var onSelect: ((MoonFeature) -> Void)?
    var onView: ((Double, Double, Double) -> Void)?

    private var baseLat = 0.0, baseLon = 0.0, baseZoom = 1.0
    private var link: CADisplayLink?
    private var velocity = SIMD2<Double>(0, 0)       // gradi al secondo (lon, lat)
    private var animTarget: (lat: Double, lon: Double, zoom: Double)?
    private var lastTick: CFTimeInterval = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        backgroundColor = .black
        setupMetal()
        labels.frame = bounds
        labels.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(labels)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
        addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:))))
        let double = UITapGestureRecognizer(target: self, action: #selector(doubleTapped))
        double.numberOfTapsRequired = 2
        addGestureRecognizer(double)
        let single = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        single.require(toFail: double)
        addGestureRecognizer(single)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilizzato") }

    deinit { link?.invalidate() }

    private func setupMetal() {
        guard let device else { showProblem("Questo dispositivo non supporta Metal."); return }
        queue = device.makeCommandQueue()
        metalLayer.device = device
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = true
        metalLayer.presentsWithTransaction = true
        metalLayer.isOpaque = true
        do {
            let lib = try device.makeLibrary(source: moonShaderSource, options: nil)
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: "moon_vs")
            d.fragmentFunction = lib.makeFunction(name: "moon_fs")
            d.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try device.makeRenderPipelineState(descriptor: d)
        } catch {
            showProblem("Impossibile preparare il globo: \(error.localizedDescription)")
        }
        let sd = MTLSamplerDescriptor()
        sd.minFilter = .linear
        sd.magFilter = .linear
        sd.mipFilter = .linear
        sd.sAddressMode = .repeat
        sd.tAddressMode = .clampToEdge
        sd.maxAnisotropy = 8
        sampler = device.makeSamplerState(descriptor: sd)
        let dd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Unorm, width: 1, height: 1, mipmapped: false)
        dd.usage = .shaderRead
        if let t = device.makeTexture(descriptor: dd) {
            var zero: [UInt8] = [0, 0]
            t.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &zero, bytesPerRow: 2)
            dummyDetail = t
        }
    }

    private func showProblem(_ text: String) {
        problem.text = text
        problem.textColor = .white
        problem.numberOfLines = 0
        problem.textAlignment = .center
        problem.font = .preferredFont(forTextStyle: .footnote)
        addSubview(problem)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = window?.screen.scale ?? traitCollection.displayScale
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = CGSize(width: max(1, bounds.width * scale), height: max(1, bounds.height * scale))
        problem.frame = bounds.insetBy(dx: 24, dy: 24)
        render()
    }

    // MARK: Immagine

    func setTexture(_ image: UIImage?) {
        guard let image, let cg = image.cgImage, device != nil else { return }
        let id = ObjectIdentifier(image)
        if id == textureIdentity { return }
        textureIdentity = id
        let w = min(cg.width, 8192)
        baseWidth = Double(w)
        let h = max(1, w / 2)
        Task.detached(priority: .userInitiated) { [weak self] in
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let ok: Bool = data.withUnsafeMutableBytes { raw -> Bool in
                guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                ctx.interpolationQuality = .high
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
                return true
            }
            guard ok else { return }
            let finalData = data
            await MainActor.run { [weak self] in self?.upload(finalData, width: w, height: h, identity: id) }
        }
    }

    private func upload(_ data: [UInt8], width: Int, height: Int, identity: ObjectIdentifier) {
        guard identity == textureIdentity, let device, let queue else { return }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: true)
        d.usage = .shaderRead
        guard let tex = device.makeTexture(descriptor: d) else { return }
        data.withUnsafeBytes { raw in
            tex.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                        withBytes: raw.baseAddress!, bytesPerRow: width * 4)
        }
        if let cmd = queue.makeCommandBuffer(), let blit = cmd.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: tex)
            blit.endEncoding()
            cmd.commit()
        }
        texture = tex
        render()
    }

    // MARK: Disegno

    private var radiusPt: CGFloat { min(bounds.width, bounds.height) / 2 * 0.94 * CGFloat(zoom) }

    private func render() {
        guard let queue, let pipeline, bounds.width > 1, bounds.height > 1 else { return }
        if let tex = texture, let drawable = metalLayer.nextDrawable() {
            let scale = metalLayer.contentsScale
            var u = MoonUniforms()
            u.center = SIMD2<Float>(Float(bounds.width * scale / 2), Float(bounds.height * scale / 2))
            u.radius = Float(radiusPt * scale)
            u.lat0 = Float(lat * Astro.rad)
            u.lon0 = Float(lon * Astro.rad)
            if let e = phase {
                let r = e * Astro.rad
                u.lit = 1
                u.lx = Float(sin(r))
                u.ly = 0
                u.lz = Float(-cos(r))
            }
            if let w = detailWindow, detailTexture != nil {
                u.dFlag = 1
                u.dLonC = Float(w.lonC * Astro.rad)
                u.dLonSpan = Float(w.lonSpan * Astro.rad)
                u.dLatN = Float(w.latN * Astro.rad)
                u.dLatSpan = Float(w.latSpan * Astro.rad)
            }
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = drawable.texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
            pass.colorAttachments[0].storeAction = .store
            if let cmd = queue.makeCommandBuffer(), let enc = cmd.makeRenderCommandEncoder(descriptor: pass) {
                enc.setRenderPipelineState(pipeline)
                enc.setFragmentBytes(&u, length: MemoryLayout<MoonUniforms>.stride, index: 0)
                enc.setFragmentTexture(tex, index: 0)
                enc.setFragmentTexture(detailTexture ?? dummyDetail, index: 1)
                if let sampler { enc.setFragmentSamplerState(sampler, index: 0) }
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                enc.endEncoding()
                cmd.commit()
                cmd.waitUntilScheduled()
                drawable.present()
            }
        }
        updateLabels()
        scheduleDetail()
        if let cb = onView {
            let la = lat, lo = Geo.wrap180(lon), zm = zoom
            DispatchQueue.main.async { cb(la, lo, zm) }
        }
    }

    // MARK: Dettaglio NASA sul globo

    private func scheduleDetail() {
        detailWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.refreshDetail() }
        detailWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: w)
    }

    /// Finestra di tasselli che serve per la vista attuale (nil se l'immagine di base basta già).
    /// - Parameter margin: allarga la zona coperta, per non ricostruire a ogni piccolo spostamento.
    private func neededWindow(margin: Double) -> DetailWindow? {
        guard bounds.width > 1, let device else { return nil }
        _ = device
        let R = Double(radiusPt)
        let hd = Double(hypot(bounds.width, bounds.height)) / 2 / R
        if hd >= 0.98 { return nil }
        let theta = asin(hd) * margin
        let latC = lat * Astro.rad
        if abs(latC) + theta >= 85 * Astro.rad { return nil }
        let halfLat = theta / Astro.rad
        let halfLon = asin(min(1, sin(theta) / cos(latC))) / Astro.rad
        let ppd = R * Double(metalLayer.contentsScale) * Astro.rad
        var z = min(MoonTileSource.maxZoom, Int(ceil(log2(max(1, ppd * 180 / 256)))))
        let basePpd = baseWidth / 360
        let lonC = Geo.wrap180(lon)
        while z >= 3 {
            if 256 * pow(2.0, Double(z)) / 180 <= basePpd * 1.5 { return nil }
            let td = 180 / pow(2.0, Double(z))
            let c0 = Int(floor((lonC - halfLon + 180) / td))
            let c1 = Int(floor((lonC + halfLon + 180) / td))
            let r0 = max(0, Int(floor((90 - min(90, lat + halfLat)) / td)))
            let r1 = min((1 << z) - 1, Int(floor((90 - max(-90, lat - halfLat)) / td)))
            let nc = c1 - c0 + 1, nr = r1 - r0 + 1
            if nc <= 12 && nr <= 12 && nc > 0 && nr > 0 {
                return DetailWindow(z: z, col0: c0, row0: r0, nc: nc, nr: nr)
            }
            z -= 1
        }
        return nil
    }

    private func windowCoversView(_ w: DetailWindow) -> Bool {
        let R = Double(radiusPt)
        let hd = Double(hypot(bounds.width, bounds.height)) / 2 / R
        if hd >= 0.98 { return false }
        let theta = asin(hd)
        let latC = lat * Astro.rad
        if abs(latC) + theta >= 85 * Astro.rad { return false }
        let halfLat = theta / Astro.rad
        let halfLon = asin(min(1, sin(theta) / cos(latC))) / Astro.rad
        var dl = lon - w.lonC
        dl -= 360 * (dl / 360).rounded()
        return abs(dl) + halfLon <= w.lonSpan / 2
            && lat + halfLat <= w.latN && lat - halfLat >= w.latN - w.latSpan
    }

    private func refreshDetail() {
        guard texture != nil else { return }
        guard let want = neededWindow(margin: 1.25) else {
            if detailTexture != nil { detailTexture = nil; detailWindow = nil; detailBuilding = nil; detailGen += 1; render() }
            return
        }
        if !detailForce, let cur = detailWindow, cur.z >= want.z, windowCoversView(cur) { return }
        detailForce = false
        if let b = detailBuilding, b.z == want.z, b.col0 == want.col0, b.row0 == want.row0, b.nc == want.nc, b.nr == want.nr { return }
        buildDetail(want)
    }

    private func buildDetail(_ w: DetailWindow) {
        detailGen += 1
        let gen = detailGen
        detailBuilding = w
        let cols = MoonTileSource.cols(w.z)
        var images: [Int: UIImage] = [:]
        var failed = 0
        var remaining = w.nc * w.nr
        for j in 0..<w.nr {
            for i in 0..<w.nc {
                let x = ((w.col0 + i) % cols + cols) % cols
                let y = w.row0 + j
                let slot = j * w.nc + i
                MoonTileCache.shared.load(w.z, x, y) { [weak self] img in
                    guard let self, gen == self.detailGen else { return }
                    if let img { images[slot] = img } else if !MoonTileCache.shared.isMissing(w.z, x, y) { failed += 1 }
                    remaining -= 1
                    if remaining == 0 { self.finishDetail(w, images: images, failed: failed, gen: gen) }
                }
            }
        }
    }

    private func finishDetail(_ w: DetailWindow, images: [Int: UIImage], failed: Int, gen: Int) {
        guard gen == detailGen, let device, let queue else { return }
        detailBuilding = nil
        let W = w.nc * 256, H = w.nr * 256
        var data = [UInt8](repeating: 0, count: W * H * 2)
        let ok: Bool = data.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: W, height: H, bitsPerComponent: 8,
                                      bytesPerRow: W * 2, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .default
            for (slot, img) in images {
                guard let cg = img.cgImage else { continue }
                let i = slot % w.nc, j = slot / w.nc
                ctx.draw(cg, in: CGRect(x: i * 256, y: H - (j + 1) * 256, width: 256, height: 256))
            }
            return true
        }
        guard ok else { return }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Unorm, width: W, height: H, mipmapped: true)
        d.usage = .shaderRead
        guard let tex = device.makeTexture(descriptor: d) else { return }
        data.withUnsafeBytes { raw in
            tex.replace(region: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0, withBytes: raw.baseAddress!, bytesPerRow: W * 2)
        }
        if let cmd = queue.makeCommandBuffer(), let blit = cmd.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: tex)
            blit.endEncoding()
            cmd.commit()
        }
        detailTexture = tex
        detailWindow = w
        render()
        if failed > 0 {
            // rete assente o lenta: riprova tra poco
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
                guard let self, self.detailGen == gen else { return }
                self.detailForce = true
                self.scheduleDetail()
            }
        }
    }

    // MARK: Nomi

    private func updateLabels() {
        guard showNames else { return }
        let R = Double(radiusPt)
        let cx = Double(bounds.width) / 2, cy = Double(bounds.height) / 2
        let la0 = lat * Astro.rad
        let sl0 = sin(la0), cl0 = cos(la0)
        var cands: [MoonLabelCandidate] = []
        cands.reserveCapacity(200)
        for f in MoonCatalog.mapOrder {
            let la = f.lat * Astro.rad
            let lo = (f.lon - lon) * Astro.rad
            let x = cos(la) * sin(lo)
            let y = cl0 * sin(la) - sl0 * cos(la) * cos(lo)
            let z = sl0 * sin(la) + cl0 * cos(la) * cos(lo)
            if z < 0.10 { continue }
            let pt = CGPoint(x: cx + x * R, y: cy - y * R)
            if pt.x < -60 || pt.x > Double(bounds.width) + 60 || pt.y < -30 || pt.y > Double(bounds.height) + 30 { continue }
            let size = f.size / 1737.4 * R * (0.45 + 0.55 * z)
            cands.append(MoonLabelCandidate(feature: f, point: pt, sizePt: CGFloat(size),
                                            alpha: CGFloat(min(1, (z - 0.10) / 0.22))))
        }
        labels.update(cands, relativeZoom: CGFloat(zoom), missionZoom: 2.0)
    }

    // MARK: Spostamenti

    func go(lat newLat: Double, lon newLon: Double, zoom newZoom: Double? = nil) {
        stopMotion()
        var target = newLon
        // percorso più breve in longitudine
        while target - lon > 180 { target -= 360 }
        while target - lon < -180 { target += 360 }
        animTarget = (max(-90, min(90, newLat)), target, newZoom ?? zoom)
        startLink()
    }

    func focus(_ f: MoonFeature) {
        let z: Double
        if f.kind == .landing || f.size <= 0 { z = 4 } else {
            // zoom con cui il rilievo misura circa 90 punti
            let R = Double(min(bounds.width, bounds.height)) / 2 * 0.94
            z = (90 / (f.size / 1737.4 * R))
        }
        go(lat: f.lat, lon: f.lon, zoom: min(Self.maxZoom, max(2.5, z)))
    }

    private func startLink() {
        if link == nil {
            let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
            l.add(to: .main, forMode: .common)
            link = l
            lastTick = 0
        }
    }

    private func stopMotion() {
        velocity = .zero
        animTarget = nil
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp
        let dt = lastTick == 0 ? 1.0 / 60 : min(0.05, now - lastTick)
        lastTick = now
        if let t = animTarget {
            let k = 1 - pow(0.0005, dt)       // avvicinamento esponenziale
            lat += (t.lat - lat) * k
            lon += (t.lon - lon) * k
            zoom += (t.zoom - zoom) * k
            if abs(t.lat - lat) < 0.02 && abs(t.lon - lon) < 0.02 && abs(t.zoom - zoom) < 0.005 {
                lat = t.lat; lon = t.lon; zoom = t.zoom
                stopMotion()
            }
        } else {
            lon += velocity.x * dt
            lat = max(-90, min(90, lat + velocity.y * dt))
            let decay = pow(0.08, dt)
            velocity *= decay
            if abs(velocity.x) < 1.5 && abs(velocity.y) < 1.5 { stopMotion() }
        }
        render()
    }

    private func degreesPerPoint() -> Double {
        let r = Double(radiusPt)
        return (180 / Double.pi) / max(r, 1)
    }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            stopMotion()
            baseLat = lat
            baseLon = lon
        case .changed:
            let t = g.translation(in: self)
            let k = degreesPerPoint()
            let stretch = 1 / max(0.25, cos(baseLat * Astro.rad))
            lon = baseLon - Double(t.x) * k * stretch
            lat = max(-90, min(90, baseLat + Double(t.y) * k))
            render()
        case .ended:
            let v = g.velocity(in: self)
            let k = degreesPerPoint()
            let stretch = 1 / max(0.25, cos(lat * Astro.rad))
            velocity = SIMD2<Double>(-Double(v.x) * k * stretch, Double(v.y) * k)
            if abs(velocity.x) > 6 || abs(velocity.y) > 6 { startLink() } else { velocity = .zero }
        default:
            break
        }
    }

    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        switch g.state {
        case .began:
            stopMotion()
            baseZoom = zoom
        case .changed:
            zoom = max(1, min(Self.maxZoom, baseZoom * Double(g.scale)))
            render()
        default:
            break
        }
    }

    @objc private func doubleTapped() {
        go(lat: lat, lon: lon, zoom: zoom > 3 ? 1 : min(Self.maxZoom, zoom * 3))
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        guard showNames else { return }
        if let f = labels.feature(at: g.location(in: self)) { onSelect?(f) }
    }
}

// MARK: - Ponte per SwiftUI

final class MoonGlobeController: ObservableObject {
    weak var view: MoonGlobeUIView?
    @Published var lat = 0.0
    @Published var lon = 0.0
    @Published var zoom = 1.0

    func go(_ lat: Double, _ lon: Double) { view?.go(lat: lat, lon: lon, zoom: 1) }
}

struct MoonGlobeRepresentable: UIViewRepresentable {
    let image: UIImage?
    let showNames: Bool
    let phase: Double?
    let controller: MoonGlobeController
    let onSelect: (MoonFeature) -> Void

    func makeUIView(context: Context) -> MoonGlobeUIView {
        let v = MoonGlobeUIView(frame: .zero)
        controller.view = v
        v.onSelect = onSelect
        v.onView = { [weak controller] la, lo, zm in
            guard let controller else { return }
            if abs(controller.lat - la) > 0.05 || abs(controller.lon - lo) > 0.05 || abs(controller.zoom - zm) > 0.02 {
                controller.lat = la
                controller.lon = lo
                controller.zoom = zm
            }
        }
        return v
    }

    func updateUIView(_ v: MoonGlobeUIView, context: Context) {
        controller.view = v
        v.onSelect = onSelect
        v.setTexture(image)
        if v.showNames != showNames { v.showNames = showNames }
        if v.phase != phase { v.phase = phase }
    }
}

// MARK: - Schermata del globo

struct MoonGlobe: View {
    @EnvironmentObject private var store: MoonTextureStore
    @StateObject private var controller = MoonGlobeController()
    @State private var showNames = true
    @State private var useCurrentPhase = false
    @State private var selected: MoonFeature?

    var body: some View {
        VStack(spacing: 8) {
            MoonGlobeRepresentable(image: store.displayImage,
                                   showNames: showNames,
                                   phase: useCurrentPhase ? MoonMath.elongation(Date()) : nil,
                                   controller: controller,
                                   onSelect: { selected = $0 })
                .frame(minHeight: 320)
                .background(Color.black)

            VStack(spacing: 8) {
                Text("Centro: \(Geo.number(abs(controller.lat), 1))°\(controller.lat >= 0 ? "N" : "S"), \(Geo.number(abs(controller.lon), 1))°\(controller.lon >= 0 ? "E" : "O")  ·  \(Geo.number(controller.zoom, 1))×")
                    .font(.caption.monospacedDigit())
                HStack {
                    Button("Lato visibile") { controller.go(0, 0) }
                    Button("Lato nascosto") { controller.go(0, 180) }
                    Button("Polo nord") { controller.go(90, 0) }
                    Button("Polo sud") { controller.go(-90, 0) }
                }
                .buttonStyle(.bordered)
                .font(.caption)
                Toggle("Mostra i nomi", isOn: $showNames)
                    .font(.footnote)
                Toggle("Illumina con la fase di adesso", isOn: $useCurrentPhase)
                    .font(.footnote)
            }
            .padding(.horizontal)
            .tint(Theme.brass)

            Text("Trascina per ruotare la Luna, pizzica per ingrandire, tocca due volte per avvicinare. I nomi seguono la superficie e compaiono quando il rilievo è abbastanza grande; tocca un nome per i dettagli. Per i dettagli più fini usa la mappa piana con «Dettaglio NASA».")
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
