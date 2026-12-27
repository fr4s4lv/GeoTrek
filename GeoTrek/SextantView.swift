import SwiftUI
import AVFoundation

// MARK: - Fotocamera

final class CameraPreviewUIView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> CameraPreviewUIView {
        let v = CameraPreviewUIView()
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ uiView: CameraPreviewUIView, context: Context) {}
}

final class CameraController: ObservableObject {
    let session = AVCaptureSession()
    @Published var authorized = true

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    self.authorized = ok
                    if ok { self.run() }
                }
            }
        default:
            authorized = false
        }
    }

    private func run() {
        authorized = true
        DispatchQueue.global(qos: .userInitiated).async {
            if self.session.inputs.isEmpty {
                self.session.beginConfiguration()
                self.session.sessionPreset = .high
                if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                   let input = try? AVCaptureDeviceInput(device: device),
                   self.session.canAddInput(input) {
                    self.session.addInput(input)
                }
                self.session.commitConfiguration()
            }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        DispatchQueue.global(qos: .userInitiated).async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }
}

// MARK: - Sestante

struct SextantView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var motion: MotionManager
    @StateObject private var camera = CameraController()
    @AppStorage("sextantTarget") private var targetID = "sun"
    @AppStorage("sextantIndex") private var indexCorrection = 0.0
    @State private var samples: [Double] = []
    @State private var collecting = false
    @State private var result: SightResult?

    private var lat: Double { sensors.location?.coordinate.latitude ?? 45.0 }
    private var lon: Double { sensors.location?.coordinate.longitude ?? 9.0 }
    private var elevation: Double { motion.sample.cameraElevation - indexCorrection }

    var body: some View {
        ZStack {
            if camera.authorized {
                CameraPreview(session: camera.session)
                    .ignoresSafeArea()
            } else {
                Theme.ink.ignoresSafeArea()
            }
            GeometryReader { geo in
                overlay(in: geo.size)
            }
            VStack {
                topPanel
                Spacer()
                bottomPanel
            }
            .padding()
        }
        .navigationTitle("Sestante")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear {
            camera.start()
            motion.start()
        }
        .onDisappear {
            camera.stop()
            motion.stop()
        }
        .onChange(of: motion.sample.gz) { _, _ in
            guard collecting else { return }
            samples.append(motion.sample.cameraElevation)
            if samples.count >= 30 { finishMeasure() }
        }
        .sheet(item: $result) { r in
            SightResultSheet(result: r, lat: lat, lon: lon, hasGPS: sensors.location != nil)
                .presentationDetents([.medium, .large])
        }
    }

    // MARK: Mirino e bersaglio

    @ViewBuilder
    private func overlay(in size: CGSize) -> some View {
        let target = Astro.reading(targetID, date: Date(), lat: lat, lon: lon)
        let pixelsPerDegree = size.height / 62          // campo visivo verticale indicativo
        let dAz = Geo.wrap180(target.azimuth - motion.sample.cameraAzimuth)
        let dAlt = target.apparentAlt - elevation
        let x = size.width / 2 + dAz * pixelsPerDegree
        let y = size.height / 2 - dAlt * pixelsPerDegree
        let visible = x > 0 && x < size.width && y > 0 && y < size.height

        ZStack {
            // mirino fisso
            Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.5).frame(width: 46, height: 46)
            Rectangle().fill(Color.white.opacity(0.9)).frame(width: 1.5, height: 90)
            Rectangle().fill(Color.white.opacity(0.9)).frame(width: 90, height: 1.5)
            if visible {
                Circle()
                    .stroke(Theme.brass, lineWidth: 2.5)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Text(Astro.name(of: targetID))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.brass)
                            .offset(y: 26)
                    )
                    .position(x: x, y: y)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    // MARK: Pannelli

    private var topPanel: some View {
        let target = Astro.reading(targetID, date: Date(), lat: lat, lon: lon)
        let dAz = Geo.wrap180(target.azimuth - motion.sample.cameraAzimuth)
        let dAlt = target.apparentAlt - elevation
        return VStack(spacing: 6) {
            Text("Altezza del mirino")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(Geo.degMin(elevation))
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit()
            if target.apparentAlt < -1 {
                Text("\(Astro.name(of: targetID)) è sotto l'orizzonte")
                    .font(.footnote)
            } else if abs(dAz) < 25 && abs(dAlt) < 28 {
                Text("\(Astro.name(of: targetID)) nel campo visivo")
                    .font(.footnote)
                    .foregroundStyle(Theme.brass)
            } else {
                Text("\(Astro.name(of: targetID)): \(dAz >= 0 ? "ruota a destra" : "ruota a sinistra") di \(Int(abs(dAz).rounded()))°, \(dAlt >= 0 ? "alza" : "abbassa") di \(Int(abs(dAlt).rounded()))°")
                    .font(.footnote)
            }
            if !motion.hasTrueNorth {
                Text("Nord non disponibile: la guida di direzione non è affidabile.")
                    .font(.caption2)
                    .foregroundStyle(Theme.signal)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var bottomPanel: some View {
        VStack(spacing: 10) {
            if !camera.authorized {
                Text("Fotocamera non autorizzata: si può misurare lo stesso, ma senza immagine. Attivala in Impostazioni.")
                    .font(.caption)
            }
            Text("Non guardare mai il Sole direttamente: inquadralo sullo schermo, per pochi secondi.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                Menu {
                    Picker("Astro", selection: $targetID) {
                        ForEach(Astro.objects) { o in Text(o.name).tag(o.id) }
                    }
                } label: {
                    Label(Astro.name(of: targetID), systemImage: "sun.max")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button { indexCorrection = motion.sample.cameraElevation } label: {
                    Label("Orizzonte", systemImage: "arrow.left.and.right").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button { startMeasure() } label: {
                    Label(collecting ? "…" : "Misura", systemImage: "scope").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(collecting)
            }
            .controlSize(.large)
            .tint(Theme.brass)
            if indexCorrection != 0 {
                Button("Azzera correzione orizzonte (\(String(format: "%+.1f", indexCorrection))°)") {
                    indexCorrection = 0
                }
                .font(.caption)
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: Misura

    private func startMeasure() {
        samples = []
        collecting = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private func finishMeasure() {
        collecting = false
        guard !samples.isEmpty else { return }
        let mean = samples.reduce(0, +) / Double(samples.count)
        let variance = samples.map { pow($0 - mean, 2) }.reduce(0, +) / Double(samples.count)
        let object = SkyObject(id: targetID, name: Astro.name(of: targetID))
        result = Astro.reduceSight(measured: mean, indexCorrection: indexCorrection, spread: sqrt(variance),
                                   object: object, date: Date(), lat: lat, lon: lon)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

extension SightResult: Identifiable {
    var id: Date { date }
}

struct SightResultSheet: View {
    let result: SightResult
    let lat: Double
    let lon: Double
    let hasGPS: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Osservazione di \(result.object.name)") {
                    LabeledContent("Ora (UTC)", value: result.date.formatted(Date.FormatStyle(date: .omitted, time: .standard, timeZone: TimeZone(identifier: "UTC") ?? .current)) + " UTC")
                    LabeledContent("Altezza misurata (Hs)", value: Geo.degMin(result.measured))
                    LabeledContent("Dispersione delle letture", value: "±\(Geo.number(result.spread * 60, 1))′")
                }
                Section("Correzioni") {
                    LabeledContent("Correzione d'orizzonte", value: "\(String(format: "%+.1f", -result.indexCorrection * 60))′")
                    LabeledContent("Rifrazione", value: "\(String(format: "%+.1f", -result.refraction * 60))′")
                    if result.parallax > 0.001 {
                        LabeledContent("Parallasse", value: "\(String(format: "%+.1f", result.parallax * 60))′")
                    }
                    LabeledContent("Altezza osservata (Ho)", value: Geo.degMin(result.observed))
                }
                Section("Retta d'altezza") {
                    LabeledContent("Altezza calcolata (Hc)", value: Geo.degMin(result.computed))
                    LabeledContent("Azimut dell'astro", value: "\(Int(result.azimuth.rounded()))° \(Geo.cardinal(result.azimuth))")
                    LabeledContent("Intercetta", value: "\(Geo.number(abs(result.interceptNM), 0)) NM \(result.interceptNM >= 0 ? "verso l'astro" : "in direzione opposta")")
                    Text(hasGPS
                         ? "Il confronto è fatto con la tua posizione GPS: per una vera navigazione astronomica useresti una posizione stimata."
                         : "Senza GPS il confronto usa una posizione di esempio (45° N, 9° E).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let latNoon = result.latitudeFromNoon {
                    Section("Latitudine dal mezzogiorno") {
                        LabeledContent("Latitudine ricavata", value: "\(Geo.degMin(abs(latNoon))) \(latNoon >= 0 ? "N" : "S")")
                        LabeledContent("Latitudine GPS", value: "\(Geo.degMin(abs(lat))) \(lat >= 0 ? "N" : "S")")
                        Text("Vale vicino alla culminazione del Sole (circa ±20 minuti dal mezzogiorno solare).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    Text("Il sensore del telefono ha un'incertezza di circa mezzo grado: ogni primo d'arco corrisponde a un miglio nautico, quindi la precisione è di qualche decina di miglia. È uno strumento didattico, non per navigare.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Risultato")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } }
            }
        }
    }
}
