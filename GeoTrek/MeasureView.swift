import SwiftUI
import ARKit
import SceneKit

/// Metro in realtà aumentata: usa fotocamera, giroscopio e, dove c'è, il LiDAR.
final class MeasureModel: NSObject, ObservableObject {
    @Published var liveDistance: Double?     // metri, dall'ultimo punto al mirino
    @Published var total = 0.0
    @Published var pointCount = 0
    @Published var onSurface = false

    let supported = ARWorldTrackingConfiguration.isSupported
    let hasLiDAR = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)

    private weak var view: ARSCNView?
    private var timer: Timer?
    private var points: [simd_float3] = []
    private var groups: [[SCNNode]] = []

    func attach(_ view: ARSCNView) {
        self.view = view
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
    }

    deinit { timer?.invalidate() }

    private func currentHit() -> simd_float3? {
        guard let view,
              let query = view.raycastQuery(from: CGPoint(x: view.bounds.midX, y: view.bounds.midY),
                                            allowing: .estimatedPlane, alignment: .any),
              let result = view.session.raycast(query).first else { return nil }
        let t = result.worldTransform.columns.3
        return simd_float3(t.x, t.y, t.z)
    }

    private func tick() {
        if let hit = currentHit() {
            onSurface = true
            if let last = points.last {
                liveDistance = Double(simd_distance(last, hit))
            } else {
                liveDistance = nil
            }
        } else {
            onSurface = false
            liveDistance = nil
        }
    }

    func addPoint() {
        guard let view, let p = currentHit() else { return }
        var nodes: [SCNNode] = []
        let sphere = SCNNode(geometry: SCNSphere(radius: 0.006))
        sphere.geometry?.firstMaterial?.diffuse.contents = UIColor.systemYellow
        sphere.simdPosition = p
        view.scene.rootNode.addChildNode(sphere)
        nodes.append(sphere)
        if let last = points.last {
            let len = simd_distance(last, p)
            if len > 0.0005 {
                let line = lineNode(from: last, to: p, length: len)
                view.scene.rootNode.addChildNode(line)
                nodes.append(line)
            }
            total += Double(len)
        }
        points.append(p)
        groups.append(nodes)
        pointCount = points.count
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func undo() {
        guard !points.isEmpty else { return }
        if let last = groups.popLast() { last.forEach { $0.removeFromParentNode() } }
        let removed = points.removeLast()
        if let prev = points.last { total = max(0, total - Double(simd_distance(prev, removed))) } else { total = 0 }
        pointCount = points.count
    }

    func clear() {
        groups.flatMap { $0 }.forEach { $0.removeFromParentNode() }
        groups.removeAll()
        points.removeAll()
        total = 0
        pointCount = 0
    }

    private func lineNode(from a: simd_float3, to b: simd_float3, length: Float) -> SCNNode {
        let cylinder = SCNCylinder(radius: 0.0025, height: CGFloat(length))
        cylinder.firstMaterial?.diffuse.contents = UIColor.systemYellow
        let node = SCNNode(geometry: cylinder)
        node.simdPosition = (a + b) / 2
        node.simdLook(at: b, up: simd_float3(0, 1, 0), localFront: simd_float3(0, 1, 0))
        return node
    }
}

struct ARMeasureView: UIViewRepresentable {
    let model: MeasureModel

    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView(frame: .zero)
        v.scene = SCNScene()
        v.automaticallyUpdatesLighting = true
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        v.session.run(config)
        model.attach(v)
        return v
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    static func dismantleUIView(_ uiView: ARSCNView, coordinator: ()) {
        uiView.session.pause()
    }
}

struct MeasureView: View {
    @StateObject private var model = MeasureModel()
    @AppStorage("measureUnit") private var unit = 0     // 0 auto, 1 cm, 2 m, 3 pollici

    private func format(_ meters: Double) -> String {
        switch unit {
        case 1: return "\(Geo.number(meters * 100, 1)) cm"
        case 2: return "\(Geo.number(meters, 2)) m"
        case 3: return "\(Geo.number(meters / 0.0254, 1)) in"
        default: return meters < 1 ? "\(Geo.number(meters * 100, 1)) cm" : "\(Geo.number(meters, 2)) m"
        }
    }

    var body: some View {
        ZStack {
            if model.supported {
                ARMeasureView(model: model)
                    .ignoresSafeArea()
                crosshair
                VStack {
                    readout
                    Spacer()
                    controls
                }
                .padding()
            } else {
                ContentUnavailableView("Realtà aumentata non disponibile",
                                       systemImage: "ruler",
                                       description: Text("Il metro funziona su un iPhone reale, non nel simulatore."))
            }
        }
        .background(Theme.ink)
        .navigationTitle("Metro")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var crosshair: some View {
        ZStack {
            Circle().stroke(model.onSurface ? Color.yellow : Color.white.opacity(0.5), lineWidth: 2).frame(width: 34, height: 34)
            Circle().fill(model.onSurface ? Color.yellow : Color.white.opacity(0.5)).frame(width: 5, height: 5)
        }
    }

    private var readout: some View {
        VStack(spacing: 6) {
            if let live = model.liveDistance {
                Text(format(live))
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            } else if model.pointCount == 0 {
                Text(model.onSurface ? "Premi Punto per iniziare" : "Inquadra una superficie e muovi il telefono")
                    .font(.subheadline)
            }
            if model.pointCount > 1 {
                Text("Totale \(format(model.total))").font(.footnote.monospacedDigit())
            }
            Text(model.hasLiDAR ? "LiDAR attivo: misura più precisa" : "Senza LiDAR la precisione è di qualche centimetro")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Unità", selection: $unit) {
                Text("Auto").tag(0)
                Text("cm").tag(1)
                Text("m").tag(2)
                Text("pollici").tag(3)
            }
            .pickerStyle(.segmented)

            HStack(spacing: 12) {
                Button { model.undo() } label: {
                    Image(systemName: "arrow.uturn.backward").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(model.pointCount == 0)

                Button { model.addPoint() } label: {
                    Label("Punto", systemImage: "plus.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.onSurface)

                Button { model.clear() } label: {
                    Image(systemName: "trash").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(model.pointCount == 0)
            }
            .controlSize(.large)
            .tint(Theme.brass)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
