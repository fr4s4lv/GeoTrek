import SwiftUI
import UIKit

/// Visualizzatore a schermo intero basato su UIScrollView: pizzico fluido centrato sulle dita,
/// zoom fino a 24 volte l'adattamento allo schermo, doppio tocco, scorrimento libero.
struct ZoomScrollView: UIViewRepresentable {
    let image: UIImage
    var background: UIColor = .white

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> FitScrollView {
        let sv = FitScrollView()
        sv.delegate = context.coordinator
        sv.showsHorizontalScrollIndicator = false
        sv.showsVerticalScrollIndicator = false
        sv.bouncesZoom = true
        sv.decelerationRate = .fast
        sv.backgroundColor = background
        let iv = UIImageView(image: image)
        iv.contentMode = .scaleAspectFit
        iv.isUserInteractionEnabled = true
        sv.addSubview(iv)
        sv.imageView = iv
        context.coordinator.imageView = iv
        context.coordinator.scrollView = sv
        let dt = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.doubleTap(_:)))
        dt.numberOfTapsRequired = 2
        iv.addGestureRecognizer(dt)
        return sv
    }

    func updateUIView(_ sv: FitScrollView, context: Context) {
        sv.backgroundColor = background
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?
        weak var scrollView: FitScrollView?

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            (scrollView as? FitScrollView)?.centerContent()
        }

        @objc func doubleTap(_ g: UITapGestureRecognizer) {
            guard let sv = scrollView, let iv = imageView else { return }
            if sv.zoomScale > sv.minimumZoomScale * 1.5 {
                sv.setZoomScale(sv.minimumZoomScale, animated: true)
            } else {
                let target = min(sv.maximumZoomScale, sv.minimumZoomScale * 5)
                let p = g.location(in: iv)
                let w = sv.bounds.width / target, h = sv.bounds.height / target
                sv.zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
            }
        }
    }
}

final class FitScrollView: UIScrollView {
    var imageView: UIImageView?
    private var lastBounds: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let iv = imageView, let img = iv.image, bounds.width > 0, bounds.height > 0 else { return }
        if lastBounds != bounds.size {
            lastBounds = bounds.size
            let fit = min(bounds.width / img.size.width, bounds.height / img.size.height)
            let oldMin = minimumZoomScale
            let wasFit = zoomScale <= oldMin * 1.01
            iv.transform = .identity
            iv.frame = CGRect(origin: .zero, size: img.size)
            contentSize = img.size
            minimumZoomScale = fit
            maximumZoomScale = fit * 24
            if wasFit || zoomScale < fit { zoomScale = fit }
        }
        centerContent()
    }

    func centerContent() {
        guard let iv = imageView else { return }
        let w = iv.frame.width, h = iv.frame.height
        let x = max(0, (bounds.width - w) / 2)
        let y = max(0, (bounds.height - h) / 2)
        iv.frame.origin = CGPoint(x: x, y: y)
    }
}
