import SwiftUI
import UIKit

/// Strato trasparente che raccoglie i gesti dell'astrolabio a schermo intero.
/// - 1 dito dentro il disco: gira la rete (cambia ora e data) oppure, se scelto, sposta tutto.
/// - 1 dito fuori dal disco: sposta tutto.
/// - 2 dita: sposta tutto (e pizzico per zoomare attorno al punto toccato).
/// - tocco: seleziona; pressione lunga: apre la mappa del cielo.
struct AstrolabeTouchLayer: UIViewRepresentable {
    var center: CGPoint
    var radius: CGFloat
    var oneFingerRotates: Bool
    var onRotate: (Double) -> Void          // gradi, positivo = senso orario
    var onPan: (CGSize) -> Void
    var onPinch: (CGFloat, CGPoint) -> Void // fattore incrementale e punto focale
    var onTap: (CGPoint) -> Void
    var onLongPress: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .clear
        v.isMultipleTouchEnabled = true
        let c = context.coordinator

        let one = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.onePan(_:)))
        one.minimumNumberOfTouches = 1
        one.maximumNumberOfTouches = 1
        one.delegate = c

        let two = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.twoPan(_:)))
        two.minimumNumberOfTouches = 2
        two.maximumNumberOfTouches = 2
        two.delegate = c

        let pinch = UIPinchGestureRecognizer(target: c, action: #selector(Coordinator.pinch(_:)))
        pinch.delegate = c

        let tap = UITapGestureRecognizer(target: c, action: #selector(Coordinator.tap(_:)))
        tap.delegate = c

        let press = UILongPressGestureRecognizer(target: c, action: #selector(Coordinator.press(_:)))
        press.minimumPressDuration = 0.8
        press.allowableMovement = 12
        press.delegate = c

        [one, two, pinch, tap, press].forEach { v.addGestureRecognizer($0) }
        return v
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: AstrolabeTouchLayer?
        private var lastAngle: Double?
        private var lastTranslation: CGPoint = .zero
        private var mode: Mode = .none
        private enum Mode { case none, rotate, pan }

        private func angle(of p: CGPoint) -> Double {
            guard let c = parent?.center else { return 0 }
            return atan2(Double(p.x - c.x), Double(c.y - p.y)) * 180 / .pi
        }

        @objc func onePan(_ g: UIPanGestureRecognizer) {
            guard let parent else { return }
            let p = g.location(in: g.view)
            switch g.state {
            case .began:
                let d = hypot(p.x - parent.center.x, p.y - parent.center.y)
                if parent.oneFingerRotates && d <= parent.radius * 1.08 && d > 6 {
                    mode = .rotate
                    lastAngle = angle(of: p)
                } else {
                    mode = .pan
                    g.setTranslation(.zero, in: g.view)
                    lastTranslation = .zero
                }
            case .changed:
                if mode == .rotate {
                    let a = angle(of: p)
                    if let last = lastAngle {
                        var d = a - last
                        while d > 180 { d -= 360 }
                        while d < -180 { d += 360 }
                        parent.onRotate(d)
                    }
                    lastAngle = a
                } else if mode == .pan {
                    let t = g.translation(in: g.view)
                    parent.onPan(CGSize(width: t.x - lastTranslation.x, height: t.y - lastTranslation.y))
                    lastTranslation = t
                }
            default:
                mode = .none
                lastAngle = nil
            }
        }

        private var lastTwo: CGPoint = .zero
        @objc func twoPan(_ g: UIPanGestureRecognizer) {
            guard let parent else { return }
            switch g.state {
            case .began:
                g.setTranslation(.zero, in: g.view)
                lastTwo = .zero
            case .changed:
                let t = g.translation(in: g.view)
                parent.onPan(CGSize(width: t.x - lastTwo.x, height: t.y - lastTwo.y))
                lastTwo = t
            default: break
            }
        }

        private var lastScale: CGFloat = 1
        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            guard let parent else { return }
            switch g.state {
            case .began:
                lastScale = 1
            case .changed:
                let factor = g.scale / lastScale
                lastScale = g.scale
                parent.onPinch(factor, g.location(in: g.view))
            default: break
            }
        }

        @objc func tap(_ g: UITapGestureRecognizer) {
            guard g.state == .ended else { return }
            parent?.onTap(g.location(in: g.view))
        }

        @objc func press(_ g: UILongPressGestureRecognizer) {
            if g.state == .began { parent?.onLongPress() }
        }

        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool {
            // pizzico e trascinamento a due dita vanno insieme
            (a is UIPinchGestureRecognizer && b is UIPanGestureRecognizer) ||
            (a is UIPanGestureRecognizer && b is UIPinchGestureRecognizer)
        }
    }
}
