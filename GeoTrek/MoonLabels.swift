import UIKit

// MARK: - Stile dei nomi sulla mappa

enum MoonLabelStyle {
    /// Carattere con grazie e corsivo, come nelle carte selenografiche tradizionali.
    static func font(_ size: CGFloat, weight: UIFont.Weight = .regular, italic: Bool = true) -> UIFont {
        var d = UIFont.systemFont(ofSize: size, weight: weight).fontDescriptor
        if let s = d.withDesign(.serif) { d = s }
        if italic, let i = d.withSymbolicTraits(.traitItalic) { d = i }
        return UIFont(descriptor: d, size: size)
    }

    static let mare = UIColor(red: 0.86, green: 0.94, blue: 1.0, alpha: 1)
    static let crater = UIColor.white
    static let relief = UIColor(red: 0.98, green: 0.88, blue: 0.66, alpha: 1)
    static let mission = UIColor(red: 1.0, green: 0.72, blue: 0.30, alpha: 1)

    /// Dimensione apparente minima (in punti dello schermo) perché il nome compaia.
    static func minimumSize(_ kind: MoonFeature.Kind) -> CGFloat {
        switch kind {
        case .mare: return 70
        case .crater: return 12
        case .mountains: return 46
        case .landing: return 0
        }
    }
}

// MARK: - Un nome sulla mappa

struct MoonLabelCandidate {
    let feature: MoonFeature
    let point: CGPoint          // posizione sullo schermo del centro del rilievo
    let sizePt: CGFloat         // dimensione apparente del rilievo, in punti
    let alpha: CGFloat
}

private final class MoonLabelView: UIView {
    let label = UILabel()
    let dot = CALayer()
    var key = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        label.numberOfLines = 1
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 1
        label.layer.shadowRadius = 2.6
        label.layer.shadowOffset = .zero
        addSubview(label)
        dot.bounds = CGRect(x: 0, y: 0, width: 5, height: 5)
        dot.cornerRadius = 2.5
        dot.borderColor = UIColor.black.withAlphaComponent(0.7).cgColor
        dot.borderWidth = 0.6
        layer.addSublayer(dot)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilizzato") }
}

/// Sovrapposizione trasparente che dispone i nomi evitando che si sovrappongano.
final class MoonLabelLayer: UIView {
    private var pool: [MoonLabelView] = []
    private var sizeCache: [String: CGSize] = [:]
    private var shown: [(feature: MoonFeature, rect: CGRect, anchor: CGPoint)] = []

    var maxLabels = 150

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilizzato") }

    /// - Parameters:
    ///   - candidates: già ordinati per importanza (i primi hanno la precedenza).
    ///   - relativeZoom: ingrandimento rispetto alla vista intera; serve per le missioni.
    ///   - missionZoom: ingrandimento da cui compaiono le missioni.
    func update(_ candidates: [MoonLabelCandidate], relativeZoom: CGFloat, missionZoom: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        shown.removeAll(keepingCapacity: true)
        var placed: [CGRect] = []
        var used = 0
        let area = bounds.insetBy(dx: -40, dy: -20)

        for c in candidates {
            if used >= maxLabels { break }
            let f = c.feature
            if f.kind == .landing {
                if relativeZoom < missionZoom { continue }
            } else if c.sizePt < MoonLabelStyle.minimumSize(f.kind) {
                continue
            }
            let spec = makeSpec(f, sizePt: c.sizePt)
            let w = spec.size.width, h = spec.size.height
            var rect: CGRect
            if spec.centered {
                rect = CGRect(x: c.point.x - w / 2, y: c.point.y - h / 2, width: w, height: h)
            } else {
                rect = CGRect(x: c.point.x + 7, y: c.point.y - h / 2, width: w, height: h)
            }
            guard area.intersects(rect) else { continue }
            let hit = rect.insetBy(dx: -3, dy: -1)
            if placed.contains(where: { $0.intersects(hit) }) { continue }
            placed.append(hit)
            if !spec.centered {
                placed.append(CGRect(x: c.point.x - 4, y: c.point.y - 4, width: 8, height: 8))
            }

            let v = view(at: used)
            if v.key != spec.key {
                v.key = spec.key
                v.label.attributedText = spec.text
                v.dot.backgroundColor = spec.color.cgColor
            }
            v.isHidden = false
            v.alpha = c.alpha
            let origin = CGPoint(x: min(rect.minX, rect.minX).rounded(), y: rect.minY.rounded())
            if spec.centered {
                v.frame = CGRect(origin: origin, size: spec.size)
                v.label.frame = CGRect(origin: .zero, size: spec.size)
                v.dot.isHidden = true
            } else {
                // il punto sta a sinistra del testo: la vista comprende entrambi
                let frame = CGRect(x: c.point.x - 4, y: origin.y, width: w + 11, height: h)
                v.frame = frame
                v.label.frame = CGRect(x: 11, y: 0, width: w, height: h)
                v.dot.position = CGPoint(x: 4, y: h / 2)
                v.dot.isHidden = false
            }
            shown.append((f, rect.insetBy(dx: -4, dy: -3), c.point))
            used += 1
        }
        if used < pool.count {
            for i in used..<pool.count { pool[i].isHidden = true }
        }
    }

    /// Il rilievo il cui nome (o puntino) sta vicino al punto toccato.
    func feature(at p: CGPoint) -> MoonFeature? {
        for s in shown where s.rect.insetBy(dx: -6, dy: -8).contains(p) { return s.feature }
        var best: (MoonFeature, CGFloat)?
        for s in shown {
            let d = hypot(s.anchor.x - p.x, s.anchor.y - p.y)
            if d < 26, d < (best?.1 ?? .infinity) { best = (s.feature, d) }
        }
        return best?.0
    }

    // MARK: Dettagli

    private func view(at index: Int) -> MoonLabelView {
        while pool.count <= index {
            let v = MoonLabelView(frame: .zero)
            addSubview(v)
            pool.append(v)
        }
        return pool[index]
    }

    private struct Spec {
        let text: NSAttributedString
        let size: CGSize
        let centered: Bool
        let color: UIColor
        let key: String
    }

    private func makeSpec(_ f: MoonFeature, sizePt: CGFloat) -> Spec {
        var size: CGFloat
        var color: UIColor
        var text = f.displayName
        var kern: CGFloat = 0
        var centered = false
        var weight: UIFont.Weight = .regular
        switch f.kind {
        case .mare:
            size = min(28, max(15, sizePt / 12))
            weight = .medium
            color = MoonLabelStyle.mare
            text = text.uppercased()
            kern = size * 0.16
            centered = true
        case .crater:
            size = min(19, max(12.5, 12 + sizePt / 40))
            weight = .medium
            color = MoonLabelStyle.crater
            centered = sizePt >= 90
        case .mountains:
            size = min(17, max(12.5, 12 + sizePt / 80))
            weight = .medium
            color = MoonLabelStyle.relief
            centered = true
        case .landing:
            size = 13.5
            color = MoonLabelStyle.mission
            weight = .semibold
        }
        size = (size * 2).rounded() / 2
        let key = "\(text)|\(size)|\(centered)"
        let font = MoonLabelStyle.font(size, weight: weight)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .kern: kern,
            .strokeColor: UIColor.black,
            .strokeWidth: -6
        ]
        let attributed = NSAttributedString(string: text, attributes: attrs)
        let measured: CGSize
        if let s = sizeCache[key] {
            measured = s
        } else {
            let r = attributed.boundingRect(with: CGSize(width: 500, height: 70), options: [.usesLineFragmentOrigin], context: nil)
            measured = CGSize(width: ceil(r.width) + 2, height: ceil(r.height) + 1)
            sizeCache[key] = measured
        }
        return Spec(text: attributed, size: measured, centered: centered, color: color, key: key)
    }
}
