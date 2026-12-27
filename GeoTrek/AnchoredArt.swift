import SwiftUI
import UIKit

// MARK: - Immagini ancorate alle stelle (formato di Stellarium: constellationsart.fab)
// Ogni riga indica, per tre stelle (numero Hipparcos), la loro posizione in pixel sull'immagine.
// Con tre punti si ricava la trasformazione immagine → schermo, quindi la figura resta sempre allineata
// alle stelle, qualunque sia la proiezione e lo zoom.

enum AnchoredArtStyle: Int {
    case hevelius = 1

    var fabName: String { "hevelius_art" }
    var filePrefix: String { "hevplate_" }
}

struct AnchoredPlate {
    let id: String
    let file: String                       // senza estensione, con prefisso
    let anchors: [(x: Double, y: Double, hip: Int)]
}

enum AnchoredArt {
    private static var plateCache: [Int: [AnchoredPlate]] = [:]
    private static var imageCache: [String: (image: Image, size: CGSize)] = [:]

    static func plates(_ style: AnchoredArtStyle) -> [AnchoredPlate] {
        if let c = plateCache[style.rawValue] { return c }
        var out: [AnchoredPlate] = []
        let url = Bundle.main.url(forResource: style.fabName, withExtension: "fab")
            ?? Bundle.main.url(forResource: style.fabName, withExtension: "fab", subdirectory: "Dati")
        if let url, let text = try? String(contentsOf: url, encoding: .utf8) {
            for line in text.split(whereSeparator: \.isNewline) {
                let p = line.split(separator: " ").map(String.init)
                guard p.count == 11, !p[0].hasPrefix("#") else { continue }
                let nums = p[2...].compactMap { Double($0) }
                guard nums.count == 9 else { continue }
                let file = style.filePrefix + p[1].replacingOccurrences(of: ".png", with: "")
                out.append(AnchoredPlate(id: p[0], file: file, anchors: [
                    (nums[0], nums[1], Int(nums[2])), (nums[3], nums[4], Int(nums[5])), (nums[6], nums[7], Int(nums[8]))]))
            }
        }
        plateCache[style.rawValue] = out
        return out
    }

    private static func image(_ file: String) -> (image: Image, size: CGSize)? {
        if let c = imageCache[file] { return c }
        let url = Bundle.main.url(forResource: file, withExtension: "png")
            ?? Bundle.main.url(forResource: file, withExtension: "png", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let px = CGSize(width: ui.size.width * ui.scale, height: ui.size.height * ui.scale)
        let entry = (Image(uiImage: ui), px)
        if imageCache.count >= 14 { imageCache.removeAll() }   // evita di tenere in memoria decine di immagini grandi
        imageCache[file] = entry
        return entry
    }

    /// Trasformazione affine pixel → schermo da tre corrispondenze.
    static func affine(_ src: [(Double, Double)], _ dst: [CGPoint]) -> CGAffineTransform? {
        let (x1, y1) = src[0], (x2, y2) = src[1], (x3, y3) = src[2]
        let det = x1 * (y2 - y3) - y1 * (x2 - x3) + (x2 * y3 - x3 * y2)
        guard abs(det) > 1e-6 else { return nil }
        func solve(_ v1: Double, _ v2: Double, _ v3: Double) -> (Double, Double, Double) {
            let a = (v1 * (y2 - y3) - y1 * (v2 - v3) + (v2 * y3 - v3 * y2)) / det
            let b = (x1 * (v2 - v3) - v1 * (x2 - x3) + (x2 * v3 - x3 * v2)) / det
            let c = (x1 * (y2 * v3 - y3 * v2) - y1 * (x2 * v3 - x3 * v2) + v1 * (x2 * y3 - x3 * y2)) / det
            return (a, b, c)
        }
        let (a, c, tx) = solve(Double(dst[0].x), Double(dst[1].x), Double(dst[2].x))
        let (b, d, ty) = solve(Double(dst[0].y), Double(dst[1].y), Double(dst[2].y))
        return CGAffineTransform(a: a, b: b, c: c, d: d, tx: tx, ty: ty)
    }

    static func draw(_ ctx: GraphicsContext, in screen: CGRect, opacity: Double, mode: ArtMode,
                     style: AnchoredArtStyle, stars: [Int: SkyPoint],
                     project: (Double, Double) -> CGPoint?) {
        guard mode != .off, !stars.isEmpty else { return }
        let focus = CGPoint(x: screen.midX, y: screen.midY)
        let maxDim = max(screen.width, screen.height)
        var items: [(plate: AnchoredPlate, t: CGAffineTransform, size: CGSize, reach: CGFloat, w: Double, d: CGFloat)] = []
        for plate in plates(style) {
            var dst: [CGPoint] = []
            var src: [(Double, Double)] = []
            for a in plate.anchors {
                guard let s = stars[a.hip], let pt = project(s.ra, s.dec) else { break }
                dst.append(pt); src.append((a.x, a.y))
            }
            guard dst.count == 3, let t = affine(src, dst), let img = image(plate.file) else { continue }
            let size = img.size
            let c = CGPoint(x: t.a * size.width * 0.5 + t.c * size.height * 0.5 + t.tx,
                            y: t.b * size.width * 0.5 + t.d * size.height * 0.5 + t.ty)
            let reach = max(hypot(t.a, t.b) * size.width, hypot(t.c, t.d) * size.height)
            let limit = 2.5 * maxDim
            guard reach > 40, reach < limit,
                  hypot(c.x - focus.x, c.y - focus.y) < 1.6 * maxDim,
                  screen.insetBy(dx: -reach, dy: -reach).contains(c) else { continue }
            var w = 1.0
            let d = hypot(c.x - focus.x, c.y - focus.y)
            if mode == .all {
                let sz = Double(min(1, max(0.25, 0.9 * maxDim / reach)))
                let centre = 0.4 + 0.6 * Double(max(0, 1 - d / (0.8 * maxDim)))
                w = sz * centre
            }
            if mode == .pointing {
                let r = 0.55 * reach
                if d >= r { continue }
                let x = 1 - Double(d / r)
                w = x * x * (3 - 2 * x)
            }
            items.append((plate, t, size, reach, w, d))
        }
        if mode == .all && items.count > 10 {
            items.sort { $0.d < $1.d }
            items = Array(items.prefix(10))
        }
        items.sort { $0.reach > $1.reach }
        for it in items {
            guard let img = image(it.plate.file) else { continue }
            var layer = ctx
            layer.opacity = opacity * it.w
            layer.concatenate(it.t)
            layer.draw(img.image, in: CGRect(origin: .zero, size: it.size))
        }
    }
}
