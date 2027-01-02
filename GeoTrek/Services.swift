import Foundation
import CoreLocation
import CoreMotion
import Combine

// MARK: - Nome del luogo (Comune, località)

struct PlaceInfo: Codable {
    var locality: String?      // Comune
    var subLocality: String?   // frazione / quartiere
    var province: String?
    var region: String?
    var country: String?
    var postalCode: String?
    var street: String?
    var nearby: String?
}

final class PlaceService: ObservableObject {
    @Published var info: PlaceInfo? = PlaceService.loadSaved()
    @Published var failed = false
    /// Vero quando il luogo mostrato è l'ultimo noto (non ancora aggiornato, per esempio senza rete).
    @Published var isStale = PlaceService.loadSaved() != nil

    private static let savedKey = "lastPlaceInfo"

    private static func loadSaved() -> PlaceInfo? {
        guard let d = UserDefaults.standard.data(forKey: savedKey) else { return nil }
        return try? JSONDecoder().decode(PlaceInfo.self, from: d)
    }

    private func save(_ p: PlaceInfo) {
        if let d = try? JSONEncoder().encode(p) { UserDefaults.standard.set(d, forKey: PlaceService.savedKey) }
    }

    private var cancellable: AnyCancellable?
    private var lastLocation: CLLocation?
    private var lastAttempt = Date.distantPast
    private var isBusy = false

    func connect(_ sensors: SensorManager) {
        guard cancellable == nil else { return }
        cancellable = sensors.locationPublisher.sink { [weak self] loc in self?.handle(loc) }
    }

    private func handle(_ loc: CLLocation) {
        guard !isBusy, loc.horizontalAccuracy < 500 else { return }
        if let last = lastLocation, info != nil, !isStale, loc.distance(from: last) < 150 { return }
        if Date().timeIntervalSince(lastAttempt) < 15 { return }
        isBusy = true
        lastAttempt = Date()
        CLGeocoder().reverseGeocodeLocation(loc, preferredLocale: Locale(identifier: "it_IT")) { [weak self] marks, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isBusy = false
                guard let m = marks?.first, error == nil else {
                    self.failed = (self.info == nil)
                    if self.info != nil { self.isStale = true }
                    return
                }
                var street = m.thoroughfare
                if let s = street, let n = m.subThoroughfare { street = "\(s), \(n)" }
                self.info = PlaceInfo(locality: m.locality,
                                      subLocality: m.subLocality,
                                      province: m.subAdministrativeArea,
                                      region: m.administrativeArea,
                                      country: m.country,
                                      postalCode: m.postalCode,
                                      street: street,
                                      nearby: m.areasOfInterest?.first)
                self.lastLocation = loc
                self.failed = false
                self.isStale = false
                if let p = self.info { self.save(p) }
            }
        }
    }
}

// MARK: - Pressione da internet (Open-Meteo)

struct PressureTrendInfo {
    var label: String
    var symbol: String
    var delta3h: Double
}

func pressureTrend(_ samples: [PressureSample]) -> PressureTrendInfo? {
    guard let last = samples.last else { return nil }
    let target = last.date.addingTimeInterval(-3 * 3600)
    guard let first = samples.min(by: { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) }) else { return nil }
    let span = last.date.timeIntervalSince(first.date)
    guard span >= 3600 else { return nil }
    let delta = (last.value - first.value) / span * 3 * 3600
    switch delta {
    case ..<(-3.5): return PressureTrendInfo(label: "In rapido calo", symbol: "arrow.down.right", delta3h: delta)
    case ..<(-1.0): return PressureTrendInfo(label: "In calo", symbol: "arrow.down.right", delta3h: delta)
    case ..<1.0: return PressureTrendInfo(label: "Stabile", symbol: "arrow.right", delta3h: delta)
    case ..<3.5: return PressureTrendInfo(label: "In aumento", symbol: "arrow.up.right", delta3h: delta)
    default: return PressureTrendInfo(label: "In rapido aumento", symbol: "arrow.up.right", delta3h: delta)
    }
}

final class WeatherService: ObservableObject {
    @Published var pressureMSL: Double?
    @Published var surfacePressure: Double?
    @Published var history: [PressureSample] = []
    @Published var updated: Date?
    @Published var isLoading = false
    @Published var failed = false

    private struct Response: Decodable {
        struct Current: Decodable {
            let pressure_msl: Double?
            let surface_pressure: Double?
        }
        struct Hourly: Decodable {
            let time: [Double]
            let pressure_msl: [Double?]
        }
        let current: Current?
        let hourly: Hourly?
    }

    func refresh(for location: CLLocation?, force: Bool = false) {
        guard let location, !isLoading else { return }
        if !force, let u = updated, Date().timeIntervalSince(u) < 600 { return }
        let lat = String(format: "%.4f", location.coordinate.latitude)
        let lon = String(format: "%.4f", location.coordinate.longitude)
        let text = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=pressure_msl,surface_pressure&hourly=pressure_msl&past_hours=48&forecast_hours=1&timeformat=unixtime"
        guard let url = URL(string: text) else { return }
        isLoading = true
        failed = false
        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                guard let data, error == nil, let r = try? JSONDecoder().decode(Response.self, from: data) else {
                    self.failed = true
                    return
                }
                self.pressureMSL = r.current?.pressure_msl
                self.surfacePressure = r.current?.surface_pressure
                if let h = r.hourly {
                    var out: [PressureSample] = []
                    for (i, t) in h.time.enumerated() where i < h.pressure_msl.count {
                        if let v = h.pressure_msl[i] {
                            out.append(PressureSample(date: Date(timeIntervalSince1970: t), value: v))
                        }
                    }
                    self.history = out
                }
                self.updated = Date()
            }
        }.resume()
    }
}

// MARK: - Giroscopio e accelerometro

struct MotionSample {
    var gx = 0.0, gy = 0.0, gz = -1.0      // gravità (g), nel sistema del telefono
    var ax = 0.0, ay = 0.0, az = 0.0       // accelerazione dell'utente (g)
    var rx = 0.0, ry = 0.0, rz = 0.0       // velocità di rotazione (rad/s)
    // elementi della matrice di rotazione (sistema di riferimento → telefono)
    var m21 = 0.0, m22 = 1.0, m31 = 0.0, m32 = 0.0, m33 = 1.0

    /// Altezza sull'orizzonte della direzione in cui guarda la fotocamera posteriore (gradi).
    var cameraElevation: Double { asin(max(-1, min(1, gz))) * 180 / .pi }
    /// Azimut (dal nord, in senso orario) della fotocamera posteriore.
    var cameraAzimuth: Double { Geo.normalized(atan2(m32, -m31) * 180 / .pi) }
    /// Altezza sull'orizzonte del bordo superiore del telefono.
    var topElevation: Double { asin(max(-1, min(1, -gy))) * 180 / .pi }
    /// Azimut del bordo superiore del telefono.
    var topAzimuth: Double { Geo.normalized(atan2(-m22, m21) * 180 / .pi) }
}

final class MotionManager: ObservableObject {
    @Published var sample = MotionSample()
    @Published var hasTrueNorth = false
    private let manager = CMMotionManager()
    private var users = 0

    var available: Bool { manager.isDeviceMotionAvailable }

    func start() {
        users += 1
        guard users == 1, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        let frames = CMMotionManager.availableAttitudeReferenceFrames()
        let north = frames.contains(.xTrueNorthZVertical)
        hasTrueNorth = north
        let frame: CMAttitudeReferenceFrame = north ? .xTrueNorthZVertical : .xArbitraryZVertical
        manager.startDeviceMotionUpdates(using: frame, to: .main) { [weak self] m, _ in
            guard let self, let m else { return }
            let r = m.attitude.rotationMatrix
            self.sample = MotionSample(gx: m.gravity.x, gy: m.gravity.y, gz: m.gravity.z,
                                       ax: m.userAcceleration.x, ay: m.userAcceleration.y, az: m.userAcceleration.z,
                                       rx: m.rotationRate.x, ry: m.rotationRate.y, rz: m.rotationRate.z,
                                       m21: r.m21, m22: r.m22, m31: r.m31, m32: r.m32, m33: r.m33)
        }
    }

    func stop() {
        users = max(0, users - 1)
        if users == 0 { manager.stopDeviceMotionUpdates() }
    }
}

// MARK: - Distanza (GPS o contapassi)

final class DistanceTracker: ObservableObject {
    enum Source: Int {
        case gps = 0, pedometer = 1
    }

    @Published var source: Source = .gps {
        didSet { UserDefaults.standard.set(source.rawValue, forKey: "distanceSource") }
    }
    @Published var running = false
    @Published var gpsDistance = 0.0
    @Published var steps = 0
    @Published var pedometerDistance = 0.0
    @Published var elapsed: TimeInterval = 0

    private let pedometer = CMPedometer()
    private var cancellable: AnyCancellable?
    private var timer: Timer?
    private var lastLocation: CLLocation?
    private var baseSteps = 0
    private var baseDistance = 0.0
    private var segmentStart: Date?
    private var accumulated: TimeInterval = 0

    init() {
        source = Source(rawValue: UserDefaults.standard.integer(forKey: "distanceSource")) ?? .gps
    }

    var stepCountingAvailable: Bool { CMPedometer.isStepCountingAvailable() }
    var distance: Double { source == .gps ? gpsDistance : pedometerDistance }

    private var stepLength: Double {
        let v = UserDefaults.standard.double(forKey: "stepLength")
        return v > 0 ? v : 0.75
    }

    func connect(_ sensors: SensorManager) {
        guard cancellable == nil else { return }
        cancellable = sensors.locationPublisher.sink { [weak self] loc in self?.handle(loc) }
    }

    private func handle(_ loc: CLLocation) {
        guard running, loc.horizontalAccuracy <= 30 else { return }
        if let last = lastLocation {
            let d = loc.distance(from: last)
            if d >= 3 {          // soglia anti-rumore
                gpsDistance += d
                lastLocation = loc
            }
        } else {
            lastLocation = loc
        }
    }

    func start() {
        guard !running else { return }
        running = true
        segmentStart = Date()
        lastLocation = nil
        startPedometer()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
    }

    func pause() {
        guard running else { return }
        accumulated += Date().timeIntervalSince(segmentStart ?? Date())
        segmentStart = nil
        running = false
        timer?.invalidate()
        timer = nil
        pedometer.stopUpdates()
        baseSteps = steps
        baseDistance = pedometerDistance
        elapsed = accumulated
    }

    func reset() {
        pause()
        accumulated = 0
        elapsed = 0
        gpsDistance = 0
        steps = 0
        pedometerDistance = 0
        baseSteps = 0
        baseDistance = 0
        lastLocation = nil
    }

    private func tick() {
        elapsed = accumulated + Date().timeIntervalSince(segmentStart ?? Date())
    }

    private func startPedometer() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.startUpdates(from: Date()) { [weak self] data, _ in
            guard let self, let data else { return }
            DispatchQueue.main.async {
                let n = data.numberOfSteps.intValue
                self.steps = self.baseSteps + n
                let d = data.distance?.doubleValue ?? Double(n) * self.stepLength
                self.pedometerDistance = self.baseDistance + d
            }
        }
    }
}

// MARK: - Registrazione del percorso

final class TrackRecorder: ObservableObject {
    enum State {
        case idle, recording, paused
    }

    @Published var state: State = .idle
    @Published var points: [TrackPoint] = []
    @Published var distance = 0.0
    @Published var ascent = 0.0
    @Published var descent = 0.0
    @Published var maxSpeed = 0.0
    @Published var elapsed: TimeInterval = 0

    private weak var sensors: SensorManager?
    private var cancellable: AnyCancellable?
    private var timer: Timer?
    private var lastLocation: CLLocation?
    private var lastAlt: Double?
    private var startDate: Date?
    private var segmentStart: Date?
    private var accumulated: TimeInterval = 0

    func connect(_ sensors: SensorManager) {
        guard cancellable == nil else { return }
        self.sensors = sensors
        cancellable = sensors.locationPublisher.sink { [weak self] loc in self?.handle(loc) }
    }

    private func handle(_ loc: CLLocation) {
        guard state == .recording, loc.horizontalAccuracy <= 30 else { return }
        var step = 0.0
        if let last = lastLocation {
            step = loc.distance(from: last)
            if step < 5 { return }
        }
        let alt = sensors?.bestAltitude ?? loc.altitude
        if let la = lastAlt {
            let diff = alt - la
            if abs(diff) >= 3 {
                if diff > 0 { ascent += diff } else { descent -= diff }
                lastAlt = alt
            }
        } else {
            lastAlt = alt
        }
        distance += step
        lastLocation = loc
        let sp = max(0, loc.speed)
        maxSpeed = max(maxSpeed, sp)
        points.append(TrackPoint(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude,
                                 alt: alt, t: loc.timestamp.timeIntervalSince1970, speed: sp))
    }

    func start() {
        guard state != .recording else { return }
        if state == .idle { startDate = Date() }
        state = .recording
        segmentStart = Date()
        lastLocation = nil
        sensors?.setBackgroundTracking(true)
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
    }

    func pause() {
        guard state == .recording else { return }
        accumulated += Date().timeIntervalSince(segmentStart ?? Date())
        segmentStart = nil
        elapsed = accumulated
        state = .paused
        timer?.invalidate()
        timer = nil
        sensors?.setBackgroundTracking(false)
    }

    /// Chiude la registrazione e restituisce il percorso (se ha abbastanza punti).
    func finish(name: String) -> Track? {
        pause()
        defer { reset() }
        guard points.count >= 2 else { return nil }
        return Track(name: name, startDate: startDate ?? Date(), duration: accumulated, distance: distance,
                     ascent: ascent, descent: descent, maxSpeed: maxSpeed, points: points)
    }

    func reset() {
        timer?.invalidate()
        timer = nil
        sensors?.setBackgroundTracking(false)
        state = .idle
        points = []
        distance = 0
        ascent = 0
        descent = 0
        maxSpeed = 0
        elapsed = 0
        accumulated = 0
        lastLocation = nil
        lastAlt = nil
        startDate = nil
        segmentStart = nil
    }

    private func tick() {
        elapsed = accumulated + Date().timeIntervalSince(segmentStart ?? Date())
    }
}
