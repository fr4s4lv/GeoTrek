import SwiftUI

/// Colori e sfarfallio delle stelle.
enum StarTwinkle {
    static let tints: [Color] = [
        Color(red: 0.62, green: 0.76, blue: 1.0),   // blu (O, B)
        Color(red: 0.80, green: 0.88, blue: 1.0),   // bianco-azzurre (A)
        Color(red: 1.0, green: 0.97, blue: 0.92),   // bianche (F)
        Color(red: 1.0, green: 0.92, blue: 0.74),   // giallo pallido (G)
        Color(red: 1.0, green: 0.80, blue: 0.54),   // arancio (K)
        Color(red: 1.0, green: 0.60, blue: 0.40)    // rosse (M)
    ]

    static func colorIndex(_ bv: Double) -> Int {
        switch bv {
        case ..<0.0: return 0
        case ..<0.3: return 1
        case ..<0.6: return 2
        case ..<0.9: return 3
        case ..<1.3: return 4
        default: return 5
        }
    }

    /// Moltiplicatore di luminosità (circa 0,6 … 1,4). Vale 1 se `time` è 0 (sfarfallio spento).
    /// Più forte vicino all'orizzonte, dove l'aria turbolenta pesa di più.
    /// Lo scintillio è una somma di oscillazioni con frequenze non multiple, quindi non si ripete in modo regolare:
    /// ogni stella ha la sua fase, e il fenomeno cresce verso l'orizzonte e per le stelle più deboli.
    static func factor(ra: Double, dec: Double, alt: Double, time: Double, mag: Double = 3) -> Double {
        if time == 0 { return 1 }
        let h: Double = sin(ra * 12.9898 + dec * 78.233) * 43758.5453
        let ph: Double = (h - h.rounded(.down)) * 6.2832
        let h2: Double = sin(ra * 39.346 + dec * 11.135) * 24634.6345
        let ph2: Double = (h2 - h2.rounded(.down)) * 6.2832
        let a: Double = 0.45 * sin(time * 4.9 + ph) + 0.33 * sin(time * 9.7 + ph2) + 0.22 * sin(time * 17.3 + ph * 1.7 + ph2)
        let low: Double = max(0, min(1, (40 - alt) / 40))
        let faint: Double = max(0.5, min(1.2, 0.6 + 0.1 * mag))
        let k: Double = (0.07 + 0.34 * low * low + 0.10 * low) * faint
        return max(0.4, 1 + a * k * 1.3)
    }
}

struct DustPoint {
    let ra: Double
    let dec: Double
    let level: Int      // 0 = bordo esterno, 2 = nucleo, 3 = fascia scura (polvere)
    var warm: Bool = false   // vicino al centro galattico: luce più calda
    // vettore unitario equatoriale, calcolato una volta sola: il disegno non richiede più funzioni trigonometriche per punto
    let vx: Double
    let vy: Double
    let vz: Double

    init(ra: Double, dec: Double, level: Int, warm: Bool = false) {
        self.ra = ra; self.dec = dec; self.level = level; self.warm = warm
        let a = ra * Double.pi / 180, d = dec * Double.pi / 180
        vx = cos(d) * cos(a); vy = cos(d) * sin(a); vz = sin(d)
    }
}

/// Granulosità della Via Lattea: migliaia di puntini debolissimi sparsi dentro i contorni.
enum MilkyWayDust {
    static func generate(rings: [[SkyPoint]]) -> [DustPoint] {
        guard rings.count >= 2 else { return [] }
        let n = rings.count
        var out: [DustPoint] = []
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        let first = max(0, n - 3)
        for idx in first..<n {
            let poly = unwrap(rings[idx])
            guard let box = bounds(poly) else { continue }
            let level = idx - first
            let target = 3200
            var tries = 0
            var found = 0
            while found < target && tries < target * 40 {
                tries += 1
                let x = box.minX + next() * (box.maxX - box.minX)
                let y = box.minY + next() * (box.maxY - box.minY)
                if inside(x, y, poly) {
                    var ra = x.truncatingRemainder(dividingBy: 360)
                    if ra < 0 { ra += 360 }
                    out.append(DustPoint(ra: ra, dec: y, level: min(2, level), warm: nearCenter(ra, y, 55)))
                    found += 1
                }
            }
        }
        // fasce scure (la «Grande Frattura»): macchie di polvere dentro il nucleo
        let core = unwrap(rings[n - 1])
        if let box = bounds(core) {
            var tries = 0, found = 0
            while found < 900 && tries < 40000 {
                tries += 1
                let x = box.minX + next() * (box.maxX - box.minX)
                let y = box.minY + next() * (box.maxY - box.minY)
                guard inside(x, y, core) else { continue }
                // le macchie si addensano in strisce: solo dove un'onda lenta è alta
                let wave = sin(x * 0.19 + y * 0.31) + 0.6 * sin(x * 0.07 - y * 0.23)
                guard wave > 0.5, next() < 0.8 else { continue }
                var ra = x.truncatingRemainder(dividingBy: 360)
                if ra < 0 { ra += 360 }
                out.append(DustPoint(ra: ra, dec: y, level: 3, warm: false))
                found += 1
            }
        }
        return out
    }

    /// Vero se il punto è entro `deg` gradi dal centro galattico (circa AR 266°, Dec −29°).
    private static func nearCenter(_ ra: Double, _ dec: Double, _ deg: Double) -> Bool {
        let a1 = ra * .pi / 180, d1 = dec * .pi / 180
        let a2 = 266.4 * .pi / 180, d2 = -28.9 * .pi / 180
        let c = sin(d1) * sin(d2) + cos(d1) * cos(d2) * cos(a1 - a2)
        return acos(max(-1, min(1, c))) * 180 / .pi < deg
    }

    private static func unwrap(_ ring: [SkyPoint]) -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        var prev = 0.0
        for (i, p) in ring.enumerated() {
            var x = p.ra
            if i > 0 {
                while x - prev > 180 { x -= 360 }
                while x - prev < -180 { x += 360 }
            }
            out.append((x, p.dec))
            prev = x
        }
        return out
    }

    private static func bounds(_ poly: [(Double, Double)]) -> (minX: Double, maxX: Double, minY: Double, maxY: Double)? {
        guard let f = poly.first else { return nil }
        var b = (minX: f.0, maxX: f.0, minY: f.1, maxY: f.1)
        for p in poly {
            b.minX = min(b.minX, p.0); b.maxX = max(b.maxX, p.0)
            b.minY = min(b.minY, p.1); b.maxY = max(b.maxY, p.1)
        }
        return b
    }

    private static func inside(_ x: Double, _ y: Double, _ poly: [(Double, Double)]) -> Bool {
        var c = false
        var j = poly.count - 1
        for i in 0..<poly.count {
            let (xi, yi) = poly[i]
            let (xj, yj) = poly[j]
            if (yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi { c.toggle() }
            j = i
        }
        return c
    }
}
