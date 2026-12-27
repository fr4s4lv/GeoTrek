import SwiftUI
import UIKit
import ImageIO

// MARK: - Campionatore della superficie

/// Superficie lunare in proiezione equirettangolare (longitudine 0° al centro), da cui leggere il colore in ogni punto.
final class MoonSampler {
    let width: Int
    let height: Int
    private let pixels: [UInt8]      // RGBA

    init(width: Int, height: Int, pixels: [UInt8]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// u: 0…1 (ovest → est), v: 0…1 (nord → sud). Interpolazione bilineare.
    @inline(__always)
    func color(u: Double, v: Double) -> (Double, Double, Double) {
        let x = min(Double(width - 1), max(0, u * Double(width) - 0.5))
        let y = min(Double(height - 1), max(0, v * Double(height) - 0.5))
        let x0 = Int(x), y0 = Int(y)
        let x1 = min(width - 1, x0 + 1), y1 = min(height - 1, y0 + 1)
        let fx = x - Double(x0), fy = y - Double(y0)
        func px(_ ix: Int, _ iy: Int) -> (Double, Double, Double) {
            let i = (iy * width + ix) * 4
            return (Double(pixels[i]), Double(pixels[i + 1]), Double(pixels[i + 2]))
        }
        let a = px(x0, y0), b = px(x1, y0), c = px(x0, y1), d = px(x1, y1)
        func mix(_ p: Double, _ q: Double, _ r: Double, _ s: Double) -> Double {
            (p * (1 - fx) + q * fx) * (1 - fy) + (r * (1 - fx) + s * fx) * fy
        }
        return (mix(a.0, b.0, c.0, d.0) / 255, mix(a.1, b.1, c.1, d.1) / 255, mix(a.2, b.2, c.2, d.2) / 255)
    }

    func uiImage() -> UIImage? {
        var copy = pixels
        return copy.withUnsafeMutableBytes { raw -> UIImage? in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let cg = ctx.makeImage() else { return nil }
            return UIImage(cgImage: cg)
        }
    }

    // MARK: Da immagine

    static func from(cgImage: CGImage, maxWidth: Int) -> MoonSampler? {
        let w = min(maxWidth, cgImage.width)
        let h = max(1, w / 2)
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ok: Bool = data.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? MoonSampler(width: w, height: h, pixels: data) : nil
    }

    // MARK: Superficie di riserva (senza immagini)

    /// Una Luna sintetica costruita dai mari e dai crateri del catalogo: serve solo finché la mappa NASA non è scaricata.
    static let procedural: MoonSampler = {
        let w = 720, h = 360
        var gray = [Double](repeating: 0.60, count: w * h)

        func hash(_ x: Int, _ y: Int) -> Double {
            var n = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263)
            n = (n ^ (n >> 13)) &* 1274126177
            return Double(n ^ (n >> 16)) / Double(UInt32.max)
        }
        func noise(_ x: Double, _ y: Double) -> Double {
            let xi = Int(floor(x)), yi = Int(floor(y))
            let fx = x - floor(x), fy = y - floor(y)
            let sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
            let a = hash(xi, yi), b = hash(xi + 1, yi), c = hash(xi, yi + 1), d = hash(xi + 1, yi + 1)
            return (a * (1 - sx) + b * sx) * (1 - sy) + (c * (1 - sx) + d * sx) * sy
        }

        // granulosità
        for y in 0..<h {
            for x in 0..<w {
                let n = 0.5 * noise(Double(x) / 6, Double(y) / 6) + 0.3 * noise(Double(x) / 2.5, Double(y) / 2.5) + 0.2 * noise(Double(x), Double(y))
                gray[y * w + x] += (n - 0.5) * 0.16
            }
        }
        // mari: macchie scure con bordi morbidi
        for f in MoonCatalog.all where f.kind == .mare {
            let radiusDeg = max(2.0, f.size / 2 / 30.3)
            stamp(&gray, w: w, h: h, lat: f.lat, lon: f.lon, radiusDeg: radiusDeg, delta: -0.30, soft: 0.45)
        }
        // crateri: piccolo anello chiaro con centro leggermente scuro
        for f in MoonCatalog.all where f.kind == .crater && f.size < 600 {
            let radiusDeg = max(0.6, f.size / 2 / 30.3)
            stamp(&gray, w: w, h: h, lat: f.lat, lon: f.lon, radiusDeg: radiusDeg * 1.5, delta: 0.07, soft: 1.0)
            stamp(&gray, w: w, h: h, lat: f.lat, lon: f.lon, radiusDeg: radiusDeg * 0.8, delta: -0.07, soft: 0.6)
        }
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        for i in 0..<(w * h) {
            let g = max(0.05, min(1, gray[i]))
            pixels[i * 4] = UInt8(g * 255)
            pixels[i * 4 + 1] = UInt8(g * 0.97 * 255)
            pixels[i * 4 + 2] = UInt8(g * 0.92 * 255)
        }
        return MoonSampler(width: w, height: h, pixels: pixels)
    }()

    private static func stamp(_ gray: inout [Double], w: Int, h: Int, lat: Double, lon: Double,
                              radiusDeg: Double, delta: Double, soft: Double) {
        let reach = radiusDeg * 1.4
        let y0 = max(0, Int((90 - lat - reach) / 180 * Double(h)))
        let y1 = min(h - 1, Int((90 - lat + reach) / 180 * Double(h)))
        let cosLat = max(0.2, cos(lat * Astro.rad))
        let lonReach = reach / cosLat
        let x0 = Int((lon - lonReach + 180) / 360 * Double(w))
        let x1 = Int((lon + lonReach + 180) / 360 * Double(w))
        guard y0 <= y1 else { return }
        for y in y0...y1 {
            let la = 90 - (Double(y) + 0.5) / Double(h) * 180
            for xr in x0...x1 {
                let x = ((xr % w) + w) % w
                let lo = (Double(x) + 0.5) / Double(w) * 360 - 180
                var dl = lo - lon
                if dl > 180 { dl -= 360 }
                if dl < -180 { dl += 360 }
                let dx = dl * cos(la * Astro.rad)
                let dy = la - lat
                let d = sqrt(dx * dx + dy * dy) / radiusDeg
                if d < 1.3 {
                    let t = d < 1 ? 1.0 : max(0, 1 - (d - 1) / 0.3)
                    let fall = 1 - pow(min(1, d), 2 + 2 * (1 - soft))
                    gray[y * w + x] += delta * max(0, fall) * t
                }
            }
        }
    }
}

// MARK: - Archivio delle immagini

@MainActor
final class MoonTextureStore: ObservableObject {
    enum Quality: String, CaseIterable, Identifiable {
        case preview, hd4k, hd8k
        var id: String { rawValue }
        var fileName: String {
            switch self {
            case .preview: return "lroc_color_poles_1k.jpg"
            case .hd4k: return "lroc_color_poles_4k.tif"
            case .hd8k: return "lroc_color_poles_8k.tif"
            }
        }
        var title: String {
            switch self {
            case .preview: return "Anteprima 1K"
            case .hd4k: return "Alta definizione 4K"
            case .hd8k: return "Massima 8K"
            }
        }
        var sizeText: String {
            switch self {
            case .preview: return "0,1 MB"
            case .hd4k: return "12 MB"
            case .hd8k: return "48 MB"
            }
        }
        var maxPixels: Int {
            switch self {
            case .preview: return 1024
            case .hd4k: return 4096
            case .hd8k: return 8192
            }
        }
        var url: URL {
            URL(string: "https://svs.gsfc.nasa.gov/vis/a000000/a004700/a004720/" + fileName)!
        }
    }

    @Published private(set) var sampler: MoonSampler = .procedural
    @Published private(set) var mapImage: UIImage?
    @Published private(set) var loadedQuality: Quality?
    @Published private(set) var busy = false
    @Published private(set) var message: String?

    private var started = false
    private static let proceduralImage: UIImage? = MoonSampler.procedural.uiImage()

    /// Immagine per la mappa piana: quella NASA se scaricata, altrimenti la Luna sintetica.
    var displayImage: UIImage? { mapImage ?? Self.proceduralImage }

    private var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Moon", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func localURL(_ q: Quality) -> URL { folder.appendingPathComponent(q.fileName) }

    func isDownloaded(_ q: Quality) -> Bool { FileManager.default.fileExists(atPath: localURL(q).path) }

    /// All'avvio usa la migliore immagine già scaricata; se manca la 4K la scarica da sola (12 MB), poi resta la scelta della 8K.
    func bootstrap() async {
        guard !started else { return }
        started = true
        var best: Quality?
        for q in [Quality.hd8k, .hd4k, .preview] where isDownloaded(q) {
            if await load(q) { best = q; break }
        }
        if best == nil { await download(.preview) }
        if best != .hd8k, best != .hd4k, !isDownloaded(.hd4k) {
            await download(.hd4k)
        }
    }

    func download(_ q: Quality) async {
        busy = true
        message = "Scarico \(q.title) (\(q.sizeText))…"
        defer { busy = false }
        do {
            if !isDownloaded(q) {
                let (tmp, response) = try await URLSession.shared.download(from: q.url)
                if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                    message = "Il server NASA ha risposto con errore \(http.statusCode)."
                    return
                }
                let dest = localURL(q)
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: tmp, to: dest)
            }
            if await load(q) {
                message = nil
            } else {
                message = "Immagine scaricata ma non leggibile."
            }
        } catch {
            message = "Download non riuscito: serve la connessione a Internet. Intanto vedi una Luna sintetica."
        }
    }

    func remove(_ q: Quality) {
        try? FileManager.default.removeItem(at: localURL(q))
        if loadedQuality == q {
            loadedQuality = nil
            mapImage = nil
            sampler = .procedural
            started = false
        }
    }

    private func load(_ q: Quality) async -> Bool {
        let url = localURL(q)
        let maxPx = q.maxPixels
        let result: (UIImage, MoonSampler)? = await Task.detached(priority: .userInitiated) {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPx
            ]
            guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
                  let sampler = MoonSampler.from(cgImage: cg, maxWidth: min(maxPx, 4096)) else { return nil }
            return (UIImage(cgImage: cg), sampler)
        }.value
        guard let (img, smp) = result else { return false }
        mapImage = img
        sampler = smp
        loadedQuality = q
        return true
    }
}

// MARK: - Disegno del disco lunare

enum MoonRenderer {
    /// Disco lunare illuminato come in cielo.
    /// - elongation: 0 nuova … 180 piena; il lato illuminato è a destra mentre cresce (emisfero nord).
    /// - southern: ruota di 180° come si vede dall'emisfero sud.
    static func phase(elongation: Double, px: Int, sampler: MoonSampler, southern: Bool) -> UIImage? {
        let e = elongation * Astro.rad
        let sx = sin(e), sz = -cos(e)
        return render(px: px, sampler: sampler, centerLat: 0, centerLon: 0, zoom: 1, southern: southern) { nx, _, nz in
            let ndotl = nx * sx + nz * sz
            let earthshine = 0.035
            guard ndotl > 0 else { return earthshine }
            // Lommel–Seeliger: a Luna piena il disco è piatto, senza ombreggiatura dal centro verso il bordo.
            let lam = 2 * ndotl / (ndotl + max(nz, 0.0001))
            let terminator = min(1, ndotl / 0.06)
            return max(earthshine, lam * terminator)
        }
    }

    /// Globo orientabile, illuminato dal punto di vista (Luna piena) o con la fase.
    static func globe(px: Int, sampler: MoonSampler, centerLat: Double, centerLon: Double, zoom: Double,
                      elongation: Double?) -> UIImage? {
        if let el = elongation {
            let e = el * Astro.rad
            let sx = sin(e), sz = -cos(e)
            return render(px: px, sampler: sampler, centerLat: centerLat, centerLon: centerLon, zoom: zoom, southern: false) { nx, _, nz in
                let ndotl = nx * sx + nz * sz
                guard ndotl > 0 else { return 0.05 }
                return max(0.05, 2 * ndotl / (ndotl + max(nz, 0.0001)) * min(1, ndotl / 0.06))
            }
        }
        return render(px: px, sampler: sampler, centerLat: centerLat, centerLon: centerLon, zoom: zoom, southern: false) { _, _, nz in
            0.82 + 0.18 * nz
        }
    }

    private static func render(px: Int, sampler: MoonSampler, centerLat: Double, centerLon: Double, zoom: Double,
                               southern: Bool, light: (Double, Double, Double) -> Double) -> UIImage? {
        var data = [UInt8](repeating: 0, count: px * px * 4)
        let lat0 = centerLat * Astro.rad
        let sinL0 = sin(lat0), cosL0 = cos(lat0)
        let gain = 1.28
        for iy in 0..<px {
            let y = (1 - (Double(iy) + 0.5) / Double(px) * 2) / zoom
            for ix in 0..<px {
                let x = ((Double(ix) + 0.5) / Double(px) * 2 - 1) / zoom
                let r2 = x * x + y * y
                if r2 >= 1 { continue }
                let z = sqrt(1 - r2)
                // coordinate sulla superficie
                let sinLat = max(-1, min(1, y * cosL0 + z * sinL0))
                let lat = asin(sinLat)
                var lon = centerLon * Astro.rad + atan2(x, z * cosL0 - y * sinL0)
                while lon > .pi { lon -= 2 * .pi }
                while lon < -.pi { lon += 2 * .pi }
                let c = sampler.color(u: lon / (2 * .pi) + 0.5, v: 0.5 - lat / .pi)
                // la normale della luce è definita nel sistema della vista (x, y, z)
                let l = light(x, y, z)
                let edge = zoom == 1 ? min(1, (1 - sqrt(r2)) * Double(px) / 2) : 1
                let alpha = max(0, min(1, edge))
                let r = UInt8(max(0, min(255, c.0 * l * gain * 255 * alpha)))
                let g = UInt8(max(0, min(255, c.1 * l * gain * 255 * alpha)))
                let b = UInt8(max(0, min(255, c.2 * l * gain * 255 * alpha)))
                let ox = southern ? px - 1 - ix : ix
                let oy = southern ? px - 1 - iy : iy
                let o = (oy * px + ox) * 4
                data[o] = r
                data[o + 1] = g
                data[o + 2] = b
                data[o + 3] = UInt8(alpha * 255)
            }
        }
        return data.withUnsafeMutableBytes { raw -> UIImage? in
            guard let ctx = CGContext(data: raw.baseAddress, width: px, height: px, bitsPerComponent: 8, bytesPerRow: px * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let cg = ctx.makeImage() else { return nil }
            return UIImage(cgImage: cg)
        }
    }
}
