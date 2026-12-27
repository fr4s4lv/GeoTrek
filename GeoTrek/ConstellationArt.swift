import SwiftUI
import UIKit

/// Incisione d'epoca di una costellazione, posizionata sul cielo.
/// Illustrazioni: tavole originali generate con Gemini in stile atlante celeste.
struct ConstellationPlate {
    let id: String          // sigla IAU
    let ra: Double          // centro dell'immagine, gradi
    let dec: Double
    let widthDeg: Double    // larghezza dell'immagine sul cielo, in gradi
    let aspect: Double      // altezza / larghezza dell'immagine
    var rotation: Double = 0   // rotazione dell'immagine attorno al suo centro, in gradi (positiva in senso orario sul cielo)
    var file: String { "art_" + id }
}

enum ConstellationArt {
    static let plates: [ConstellationPlate] = [
        ConstellationPlate(id: "And", ra: 10.51, dec: 38.76, widthDeg: 49.1, aspect: 1.0000),
        ConstellationPlate(id: "Ant", ra: 154.36, dec: -34.72, widthDeg: 27.6, aspect: 1.0000),
        ConstellationPlate(id: "Aps", ra: 237.39, dec: -78.47, widthDeg: 9.1, aspect: 1.0000),
        ConstellationPlate(id: "Aql", ra: 293.81, dec: 1.37, widthDeg: 31.8, aspect: 1.0000),
        ConstellationPlate(id: "Aqr", ra: 327.06, dec: -10.67, widthDeg: 60.4, aspect: 1.0000, rotation: 10.0),
        ConstellationPlate(id: "Ara", ra: 256.15, dec: -53.59, widthDeg: 24.3, aspect: 0.9970),
        ConstellationPlate(id: "Ari", ra: 35.31, dec: 24.02, widthDeg: 20.3, aspect: 1.0000),
        ConstellationPlate(id: "Aur", ra: 90.44, dec: 41.68, widthDeg: 40.0, aspect: 1.0000),
        ConstellationPlate(id: "Boo", ra: 214.55, dec: 32.69, widthDeg: 56.1, aspect: 0.9970),
        ConstellationPlate(id: "CMa", ra: 102.10, dec: -24.78, widthDeg: 31.2, aspect: 1.0000),
        ConstellationPlate(id: "CMi", ra: 113.17, dec: 7.67, widthDeg: 6.0, aspect: 0.9970),
        ConstellationPlate(id: "CVn", ra: 191.30, dec: 39.76, widthDeg: 6.3, aspect: 1.0000),
        ConstellationPlate(id: "Cae", ra: 72.40, dec: -40.86, widthDeg: 14.3, aspect: 1.0000),
        ConstellationPlate(id: "Cam", ra: 74.94, dec: 67.98, widthDeg: 33.0, aspect: 0.9970),
        ConstellationPlate(id: "Cap", ra: 314.76, dec: -19.18, widthDeg: 34.1, aspect: 1.0000, rotation: 15.0),
        ConstellationPlate(id: "Car", ra: 133.76, dec: -57.98, widthDeg: 63.0, aspect: 1.0000),
        ConstellationPlate(id: "Cas", ra: 15.02, dec: 61.31, widthDeg: 20.6, aspect: 1.0000),
        ConstellationPlate(id: "Cen", ra: 205.34, dec: -45.10, widthDeg: 59.1, aspect: 1.0000),
        ConstellationPlate(id: "Cep", ra: 342.48, dec: 67.48, widthDeg: 28.7, aspect: 0.9970, rotation: 10.0),
        ConstellationPlate(id: "Cet", ra: 22.84, dec: -2.57, widthDeg: 65.3, aspect: 1.0000),
        ConstellationPlate(id: "Cha", ra: 151.00, dec: -79.17, widthDeg: 19.5, aspect: 1.0030),
        ConstellationPlate(id: "Cir", ra: 226.47, dec: -62.88, widthDeg: 9.8, aspect: 1.0030),
        ConstellationPlate(id: "Cnc", ra: 133.97, dec: 21.76, widthDeg: 31.3, aspect: 1.0000, rotation: 10.0),
        ConstellationPlate(id: "Col", ra: 88.70, dec: -37.56, widthDeg: 18.2, aspect: 0.9970),
        ConstellationPlate(id: "Com", ra: 192.98, dec: 22.57, widthDeg: 17.3, aspect: 0.9970),
        ConstellationPlate(id: "CrA", ra: 283.72, dec: -40.91, widthDeg: 12.5, aspect: 1.0000),
        ConstellationPlate(id: "CrB", ra: 235.63, dec: 28.98, widthDeg: 14.6, aspect: 1.0000),
        ConstellationPlate(id: "Crt", ra: 173.97, dec: -15.31, widthDeg: 24.7, aspect: 1.0000),
        ConstellationPlate(id: "Cru", ra: 189.41, dec: -61.04, widthDeg: 11.4, aspect: 1.0000),
        ConstellationPlate(id: "Crv", ra: 184.87, dec: -18.75, widthDeg: 15.7, aspect: 0.9970),
        ConstellationPlate(id: "Cyg", ra: 298.33, dec: 38.05, widthDeg: 42.4, aspect: 1.0000, rotation: 173.9),
        ConstellationPlate(id: "Del", ra: 311.60, dec: 13.65, widthDeg: 8.2, aspect: 1.0000, rotation: -5.0),
        ConstellationPlate(id: "Dor", ra: 73.05, dec: -59.78, widthDeg: 22.1, aspect: 1.0000),
        ConstellationPlate(id: "Dra", ra: 244.92, dec: 71.45, widthDeg: 72.0, aspect: 1.0000),
        ConstellationPlate(id: "Equ", ra: 318.24, dec: 6.93, widthDeg: 8.2, aspect: 1.0030),
        ConstellationPlate(id: "Eri", ra: 59.08, dec: -34.73, widthDeg: 75.6, aspect: 1.0030),
        ConstellationPlate(id: "For", ra: 41.95, dec: -31.45, widthDeg: 23.9, aspect: 1.0030),
        ConstellationPlate(id: "Gem", ra: 104.65, dec: 22.81, widthDeg: 33.2, aspect: 0.9970),
        ConstellationPlate(id: "Gru", ra: 335.73, dec: -44.94, widthDeg: 24.1, aspect: 1.0000),
        ConstellationPlate(id: "Her", ra: 259.41, dec: 28.66, widthDeg: 51.5, aspect: 1.0030),
        ConstellationPlate(id: "Hor", ra: 54.23, dec: -54.98, widthDeg: 31.9, aspect: 1.0030),
        ConstellationPlate(id: "Hya", ra: 157.61, dec: -38.27, widthDeg: 99.9, aspect: 1.0000, rotation: -5.0),
        ConstellationPlate(id: "Hyi", ra: 32.71, dec: -70.99, widthDeg: 28.0, aspect: 1.0030),
        ConstellationPlate(id: "Ind", ra: 319.36, dec: -52.30, widthDeg: 22.9, aspect: 1.0000),
        ConstellationPlate(id: "LMi", ra: 154.51, dec: 34.80, widthDeg: 25.5, aspect: 1.0030),
        ConstellationPlate(id: "Lac", ra: 336.72, dec: 44.50, widthDeg: 21.5, aspect: 1.0030),
        ConstellationPlate(id: "Leo", ra: 158.75, dec: 14.46, widthDeg: 34.1, aspect: 1.0000),
        ConstellationPlate(id: "Lep", ra: 83.04, dec: -15.97, widthDeg: 17.9, aspect: 1.0000, rotation: -10.0),
        ConstellationPlate(id: "Lib", ra: 226.47, dec: -16.50, widthDeg: 33.5, aspect: 1.0030, rotation: -25.0),
        ConstellationPlate(id: "Lup", ra: 231.44, dec: -41.34, widthDeg: 33.6, aspect: 1.0000),
        ConstellationPlate(id: "Lyn", ra: 118.89, dec: 44.74, widthDeg: 36.9, aspect: 1.0000, rotation: -15.0),
        ConstellationPlate(id: "Lyr", ra: 281.63, dec: 35.76, widthDeg: 11.0, aspect: 1.0030),
        ConstellationPlate(id: "Men", ra: 82.79, dec: -72.40, widthDeg: 9.4, aspect: 1.0000),
        ConstellationPlate(id: "Mic", ra: 315.99, dec: -37.71, widthDeg: 19.2, aspect: 1.0000),
        ConstellationPlate(id: "Mon", ra: 106.08, dec: -0.16, widthDeg: 44.8, aspect: 1.0000),
        ConstellationPlate(id: "Mus", ra: 185.09, dec: -69.59, widthDeg: 11.6, aspect: 1.0030),
        ConstellationPlate(id: "Nor", ra: 245.06, dec: -48.45, widthDeg: 8.7, aspect: 1.0030),
        ConstellationPlate(id: "Oct", ra: 307.08, dec: -85.00, widthDeg: 21.9, aspect: 0.9970),
        ConstellationPlate(id: "Oph", ra: 260.92, dec: -3.69, widthDeg: 69.7, aspect: 1.0000),
        ConstellationPlate(id: "Ori", ra: 89.16, dec: 12.27, widthDeg: 49.6, aspect: 1.0000, rotation: 15.0),
        ConstellationPlate(id: "Pav", ra: 296.33, dec: -64.45, widthDeg: 37.5, aspect: 0.9970),
        ConstellationPlate(id: "Peg", ra: 345.22, dec: 14.30, widthDeg: 54.4, aspect: 1.0030),
        ConstellationPlate(id: "Per", ra: 48.53, dec: 43.55, widthDeg: 34.1, aspect: 1.0000),
        ConstellationPlate(id: "Phe", ra: 13.11, dec: -48.44, widthDeg: 22.8, aspect: 1.0000),
        ConstellationPlate(id: "PsA", ra: 334.99, dec: -28.37, widthDeg: 24.2, aspect: 0.9970),
        ConstellationPlate(id: "Psc", ra: 5.58, dec: 17.47, widthDeg: 67.3, aspect: 0.9970),
        ConstellationPlate(id: "Pup", ra: 111.24, dec: -40.16, widthDeg: 34.7, aspect: 1.0000),
        ConstellationPlate(id: "Pyx", ra: 128.74, dec: -32.90, widthDeg: 23.5, aspect: 1.0000),
        ConstellationPlate(id: "Ret", ra: 60.46, dec: -61.80, widthDeg: 9.3, aspect: 1.0000),
        ConstellationPlate(id: "Scl", ra: 1.66, dec: -29.94, widthDeg: 41.7, aspect: 0.9970),
        ConstellationPlate(id: "Sco", ra: 250.63, dec: -34.11, widthDeg: 37.0, aspect: 1.0030, rotation: -15.0),
        ConstellationPlate(id: "Ser", ra: 271.49, dec: -2.44, widthDeg: 43.1, aspect: 1.0000),
        ConstellationPlate(id: "Sex", ra: 152.93, dec: -3.98, widthDeg: 16.0, aspect: 0.9970),
        ConstellationPlate(id: "Sge", ra: 297.38, dec: 18.88, widthDeg: 8.3, aspect: 1.0030),
        ConstellationPlate(id: "Sgr", ra: 283.45, dec: -32.95, widthDeg: 45.0, aspect: 1.0000),
        ConstellationPlate(id: "Tau", ra: 70.26, dec: 19.02, widthDeg: 49.5, aspect: 1.0000, rotation: -15.0),
        ConstellationPlate(id: "Tel", ra: 274.60, dec: -47.81, widthDeg: 6.0, aspect: 1.0000),
        ConstellationPlate(id: "TrA", ra: 238.89, dec: -66.44, widthDeg: 16.8, aspect: 0.9970),
        ConstellationPlate(id: "Tri", ra: 31.02, dec: 32.76, widthDeg: 7.9, aspect: 1.0000),
        ConstellationPlate(id: "Tuc", ra: 350.06, dec: -61.95, widthDeg: 25.0, aspect: 1.0000),
        ConstellationPlate(id: "UMa", ra: 172.25, dec: 50.15, widthDeg: 66.8, aspect: 1.0000),
        ConstellationPlate(id: "UMi", ra: 236.91, dec: 77.88, widthDeg: 18.6, aspect: 1.0000, rotation: -5.0),
        ConstellationPlate(id: "Vel", ra: 140.87, dec: -46.83, widthDeg: 42.1, aspect: 0.9970),
        ConstellationPlate(id: "Vir", ra: 196.99, dec: -1.60, widthDeg: 67.7, aspect: 0.9970),
        ConstellationPlate(id: "Vol", ra: 122.00, dec: -68.24, widthDeg: 17.2, aspect: 0.9970),
        ConstellationPlate(id: "Vul", ra: 297.51, dec: 25.34, widthDeg: 25.9, aspect: 1.0030),
        ConstellationPlate(id: "Sct", ra: 279.41, dec: -9.99, widthDeg: 13.2, aspect: 0.9630),
        ConstellationPlate(id: "Pic", ra: 92.89, dec: -49.60, widthDeg: 15.7, aspect: 0.9455),
    ]

    private static var cache: [String: Image] = [:]

    private static var guidaCache: [String: Image] = [:]

    /// Porzione della carta dettagliata di Roberto Mura (CC BY-SA 4.0) relativa alla costellazione.
    static func guida(_ id: String) -> Image? {
        let file = "guida_" + id
        if let img = guidaCache[file] { return img }
        let url = Bundle.main.url(forResource: file, withExtension: "jpg")
            ?? Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let img = Image(uiImage: ui)
        guidaCache[file] = img
        return img
    }

    /// Immagine UIKit (per lo zoom a schermo intero), caricata dal bundle senza cache.
    static func uiImage(_ file: String) -> UIImage? {
        let url = Bundle.main.url(forResource: file, withExtension: "jpg")
            ?? Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art")
        guard let url else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    private static var iauCache: [String: Image] = [:]

    /// Carta IAU / Sky & Telescope (file Art/iau_<sigla>.jpg; per il Serpente anche iau_Ser2 = Serpens Cauda).
    static func iau(_ file: String) -> Image? {
        if let img = iauCache[file] { return img }
        let url = Bundle.main.url(forResource: file, withExtension: "jpg")
            ?? Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let img = Image(uiImage: ui)
        iauCache[file] = img
        return img
    }

    private static var fotoCache: [String: Image] = [:]

    /// Fotografia del cielo (E. Slawik / NOIRLab, progetto 88 Constellations): Art/foto_<sigla>.jpg (Serpente anche foto_Ser2).
    static func foto(_ file: String) -> Image? {
        if let img = fotoCache[file] { return img }
        let url = Bundle.main.url(forResource: file, withExtension: "jpg")
            ?? Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let img = Image(uiImage: ui)
        fotoCache[file] = img
        return img
    }

    private static var bayerCache: [String: Image] = [:]

    /// Tavola dell'Uranometria di Bayer (1603 o edizione 1624), se presente nell'app.
    static func bayer(_ id: String) -> Image? {
        let file = "bayer_" + id
        if let img = bayerCache[file] { return img }
        let url = Bundle.main.url(forResource: file, withExtension: "jpg")
            ?? Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let img = Image(uiImage: ui)
        bayerCache[file] = img
        return img
    }

    static func image(_ file: String) -> Image? {
        if let img = cache[file] { return img }
        let url = Bundle.main.url(forResource: file, withExtension: "png")
            ?? Bundle.main.url(forResource: file, withExtension: "png", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let img = Image(uiImage: ui)
        cache[file] = img
        return img
    }

    /// Trasformazione dall'immagine (quadrato unitario) allo schermo, ricavata da come
    /// la proiezione corrente orienta il nord e l'est nel punto centrale dell'incisione.
    static func transform(_ p: ConstellationPlate, project: (Double, Double) -> CGPoint?) -> CGAffineTransform? {
        let step = 2.0
        let cosDec = max(0.2, cos(p.dec * Double.pi / 180))
        guard let p0 = project(p.ra, p.dec),
              let pn = project(p.ra, min(89, p.dec + step)),
              let pe = project(p.ra + step / cosDec, p.dec) else { return nil }
        let nx = Double(pn.x - p0.x) / step, ny = Double(pn.y - p0.y) / step
        let ex = Double(pe.x - p0.x) / step, ey = Double(pe.y - p0.y) / step
        let w = p.widthDeg, h = p.widthDeg * p.aspect
        let phi = p.rotation * Double.pi / 180
        let cs = cos(phi), sn = sin(phi)
        // u, v: scostamento (in gradi) dal centro verso ovest e verso sud, dopo la rotazione dell'immagine
        let u0 = -0.5 * w * cs + 0.5 * h * sn
        let v0 = -0.5 * w * sn - 0.5 * h * cs
        let ax = -(ex * w * cs + nx * w * sn), ay = -(ey * w * cs + ny * w * sn)
        let cx = ex * h * sn - nx * h * cs, cy = ey * h * sn - ny * h * cs
        return CGAffineTransform(a: CGFloat(ax), b: CGFloat(ay),
                                 c: CGFloat(cx), d: CGFloat(cy),
                                 tx: p0.x - CGFloat(ex * u0 + nx * v0),
                                 ty: p0.y - CGFloat(ey * u0 + ny * v0))
    }

    /// Disegna tutte le incisioni visibili con la proiezione data.
    /// Ordina dalle più grandi alle più piccole, così le piccole restano visibili sopra le grandi.
    /// In modalità «al puntamento» disegna solo l'immagine su cui cade il centro dello schermo, con dissolvenza.
    static func draw(_ ctx: GraphicsContext, in screen: CGRect, opacity: Double, mode: ArtMode,
                     project: (Double, Double) -> CGPoint?) {
        guard mode != .off else { return }
        let focus = CGPoint(x: screen.midX, y: screen.midY)
        var items: [(plate: ConstellationPlate, t: CGAffineTransform, reach: CGFloat, w: Double, d: CGFloat)] = []
        for plate in plates {
            guard let t = transform(plate, project: project) else { continue }
            let c = CGPoint(x: t.a * 0.5 + t.c * 0.5 + t.tx, y: t.b * 0.5 + t.d * 0.5 + t.ty)
            let reach = max(hypot(t.a, t.b), hypot(t.c, t.d))
            // niente immagini ingigantite dalla proiezione: oltre ~2,5 schermi di lato restano fuori
            let limit = 2.5 * max(screen.width, screen.height)
            guard reach > 40, reach < limit,
                  hypot(c.x - focus.x, c.y - focus.y) < 1.6 * max(screen.width, screen.height),
                  screen.insetBy(dx: -reach, dy: -reach).contains(c) else { continue }
            var w = 1.0
            let d = hypot(c.x - focus.x, c.y - focus.y)
            if mode == .all {
                // le immagini enormi (più grandi dello schermo) restano tenui, così non coprono tutto
                let maxDim = max(screen.width, screen.height)
                let size = Double(min(1, max(0.25, 0.9 * maxDim / reach)))
                let centre = 0.4 + 0.6 * Double(max(0, 1 - d / (0.8 * maxDim)))
                w = size * centre
            }
            if mode == .pointing {
                let r = 0.55 * reach
                if d >= r { continue }
                let x = 1 - Double(d / r)
                w = x * x * (3 - 2 * x)
            }
            items.append((plate, t, reach, w, d))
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
            layer.draw(img, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }
}

/// Come mostrare le immagini delle costellazioni.
enum ArtMode: Int {
    case off = 0, pointing = 1, all = 2
}

/// Via Lattea: contorni a più livelli sfumati, dal blu-grigio esterno al nucleo color crema.
enum MilkyWayRenderer {
    /// Come `draw`, ma ritaglia i contorni sull'emisfero davanti alla camera (z > zMin) prima di proiettarli.
    /// Così nessun vertice finisce lontanissimo dallo schermo e non nascono «velature» a bordi dritti.
    static func drawClipped(_ ctx: GraphicsContext, rings: [[SkyPoint]], blur soft: CGFloat, boost: Double = 1,
                            zMin: Double = -0.2,
                            camera: (Double, Double) -> (x: Double, y: Double, z: Double),
                            screen: ((x: Double, y: Double, z: Double)) -> CGPoint) {
        guard !rings.isEmpty else { return }
        let n = rings.count
        typealias V = (x: Double, y: Double, z: Double)
        for (i, ring) in rings.enumerated() {
            let pts: [V] = ring.map { camera($0.ra, $0.dec) }
            guard pts.count > 2 else { continue }
            // Sutherland–Hodgman contro il piano z = zMin
            var out: [V] = []
            for k in 0..<pts.count {
                let a = pts[k], b = pts[(k + 1) % pts.count]
                let ain = a.z >= zMin, bin = b.z >= zMin
                if ain { out.append(a) }
                if ain != bin {
                    let t = (zMin - a.z) / (b.z - a.z)
                    var m: V = (a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
                    let len = (m.x * m.x + m.y * m.y + m.z * m.z).squareRoot()
                    if len > 1e-9 { m = (m.x / len, m.y / len, m.z / len) }
                    out.append(m)
                }
            }
            guard out.count > 2 else { continue }
            var path = Path()
            for (k, v) in out.enumerated() {
                let p = screen(v)
                if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            let t = n > 1 ? Double(i) / Double(n - 1) : 0.5
            let col = Color(red: 0.50 + 0.50 * t, green: 0.60 + 0.33 * t, blue: 0.86 - 0.12 * t)
            let a = (0.04 + 0.03 * t) * boost
            ctx.fill(path, with: .color(col.opacity(a)))
            ctx.stroke(path, with: .color(col.opacity(a * 0.7)), style: StrokeStyle(lineWidth: soft, lineJoin: .round))
            ctx.stroke(path, with: .color(col.opacity(a * 0.45)), style: StrokeStyle(lineWidth: soft * 2.2, lineJoin: .round))
        }
    }

    /// `soft` = spessore (in punti) dell'alone che ammorbidisce i contorni, senza filtri costosi.
    static func draw(_ ctx: GraphicsContext, rings: [[SkyPoint]], blur soft: CGFloat, boost: Double = 1,
                     project: (Double, Double) -> CGPoint?) {
        guard !rings.isEmpty else { return }
        let n = rings.count
        for (i, ring) in rings.enumerated() {
            var path = Path()
            var ok = true
            for (k, q) in ring.enumerated() {
                guard let p = project(q.ra, q.dec) else { ok = false; break }
                if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            guard ok else { continue }
            path.closeSubpath()
            let t = n > 1 ? Double(i) / Double(n - 1) : 0.5
            let col = Color(red: 0.50 + 0.50 * t, green: 0.60 + 0.33 * t, blue: 0.86 - 0.12 * t)
            let a = (0.04 + 0.03 * t) * boost
            ctx.fill(path, with: .color(col.opacity(a)))
            ctx.stroke(path, with: .color(col.opacity(a * 0.7)), style: StrokeStyle(lineWidth: soft, lineJoin: .round))
            ctx.stroke(path, with: .color(col.opacity(a * 0.45)), style: StrokeStyle(lineWidth: soft * 2.2, lineJoin: .round))
        }
    }
}
