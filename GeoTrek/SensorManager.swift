import Foundation
import CoreLocation
import CoreMotion
import Combine

struct PressureSample: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double   // hPa
}

/// Raccoglie i dati di GPS, bussola (magnetometro) e barometro.
final class SensorManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var authStatus: CLAuthorizationStatus = .notDetermined
    @Published var speed: Double = 0          // m/s, dal GPS

    /// Direzione "srotolata" (può superare 360°) per animazioni fluide senza scatti al passaggio dal nord.
    @Published var headingUnwrapped: Double = 0
    @Published var hasHeading = false
    @Published var headingAccuracy: Double = -1

    @Published var pressure: Double?          // hPa alla quota attuale
    @Published var relativeAltitude: Double = 0
    @Published var baroOffset: Double?
    @Published var pressureHistory: [PressureSample] = []   // pressione ridotta al livello del mare

    /// 0 = barometro, 1 = GPS
    @Published var preferredAltitude: Int = UserDefaults.standard.integer(forKey: "preferredAltitude") {
        didSet { UserDefaults.standard.set(preferredAltitude, forKey: "preferredAltitude") }
    }

    @Published var useTrueNorth: Bool = UserDefaults.standard.object(forKey: "useTrueNorth") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(useTrueNorth, forKey: "useTrueNorth")
            if let h = lastHeading { apply(h) }
        }
    }

    /// Ogni posizione ricevuta viene inoltrata a distanza, percorso, ecc.
    let locationPublisher = PassthroughSubject<CLLocation, Never>()

    private let manager = CLLocationManager()
    private let altimeter = CMAltimeter()
    private var started = false
    private var lastHeading: CLHeading?
    private var lastRawHeading: Double?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        manager.headingFilter = 1
        manager.activityType = .fitness
        manager.pausesLocationUpdatesAutomatically = false
        authStatus = manager.authorizationStatus
    }

    // MARK: Avvio

    func start() {
        guard !started else { return }
        started = true
        manager.requestWhenInUseAuthorization()
        startUpdates()
        startAltimeter()
    }

    private func startUpdates() {
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
    }

    private func startAltimeter() {
        guard CMAltimeter.isRelativeAltitudeAvailable() else { return }
        altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            self.pressure = data.pressure.doubleValue * 10   // kPa → hPa
            self.relativeAltitude = data.relativeAltitude.doubleValue
            self.calibrateIfNeeded(force: false)
            self.appendPressureSample()
        }
    }

    /// Permette al percorso di continuare a registrare con lo schermo spento.
    func setBackgroundTracking(_ on: Bool) {
        let allowed = UserDefaults.standard.object(forKey: "backgroundTracking") as? Bool ?? true
        let enable = on && allowed
        manager.allowsBackgroundLocationUpdates = enable
        manager.showsBackgroundLocationIndicator = enable
    }

    // MARK: Altitudine

    var baroAvailable: Bool { CMAltimeter.isRelativeAltitudeAvailable() }

    var gpsAltitude: Double? {
        if let l = location, l.verticalAccuracy > 0 { return l.altitude }
        return nil
    }

    /// Quota dal barometro, tarato sul GPS (il barometro misura solo variazioni).
    var baroAltitude: Double? {
        if let offset = baroOffset, pressure != nil { return offset + relativeAltitude }
        return nil
    }

    /// Quota secondo la scelta fatta dall'utente (con ripiego sul GPS se il barometro non è pronto).
    var bestAltitude: Double? {
        if preferredAltitude == 0 { return baroAltitude ?? gpsAltitude }
        return gpsAltitude
    }

    var altitudeSource: String {
        if preferredAltitude == 0 {
            if baroAltitude != nil { return "Barometro, tarato sul GPS" }
            if gpsAltitude != nil { return baroAvailable ? "GPS (il barometro si sta tarando)" : "GPS (barometro non disponibile)" }
        } else if gpsAltitude != nil {
            return "GPS"
        }
        return "In attesa del segnale…"
    }

    func recalibrate() {
        baroOffset = nil
        calibrateIfNeeded(force: true)
    }

    private func calibrateIfNeeded(force: Bool) {
        guard baroOffset == nil, pressure != nil, let l = location, l.verticalAccuracy > 0 else { return }
        if force || l.verticalAccuracy <= 15 {
            baroOffset = l.altitude - relativeAltitude
        }
    }

    // MARK: Pressione

    /// Pressione ridotta al livello del mare (formula dell'atmosfera standard).
    var seaLevelPressure: Double? {
        guard let p = pressure else { return nil }
        let h = gpsAltitude ?? baroAltitude ?? 0
        return p / pow(1 - h / 44330.0, 5.255)
    }

    private func appendPressureSample() {
        guard gpsAltitude != nil, let sl = seaLevelPressure else { return }
        if let last = pressureHistory.last, Date().timeIntervalSince(last.date) < 20 { return }
        pressureHistory.append(PressureSample(date: Date(), value: sl))
        let limit = Date().addingTimeInterval(-8 * 3600)
        pressureHistory.removeAll { $0.date < limit }
    }

    // MARK: Direzione

    /// Direzione in gradi, 0–360.
    var heading: Double { Geo.normalized(headingUnwrapped) }

    /// Declinazione magnetica (gradi, positiva a est), se il sistema l'ha calcolata.
    var declination: Double? {
        guard let h = lastHeading, h.trueHeading >= 0, h.magneticHeading >= 0 else { return nil }
        var d = h.trueHeading - h.magneticHeading
        while d > 180 { d -= 360 }
        while d < -180 { d += 360 }
        return d
    }

    private func apply(_ h: CLHeading) {
        lastHeading = h
        let raw = (useTrueNorth && h.trueHeading >= 0) ? h.trueHeading : h.magneticHeading
        guard raw >= 0 else { return }
        if let previous = lastRawHeading {
            var delta = raw - previous
            while delta > 180 { delta -= 360 }
            while delta < -180 { delta += 360 }
            headingUnwrapped += delta
        } else {
            headingUnwrapped = raw
        }
        lastRawHeading = raw
        headingAccuracy = h.headingAccuracy
        hasHeading = true
    }

    // MARK: CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let valid = locations.filter { $0.horizontalAccuracy >= 0 }
        guard let l = valid.last else { return }
        location = l
        speed = l.speed >= 0 ? l.speed : 0
        calibrateIfNeeded(force: false)
        for item in valid { locationPublisher.send(item) }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        apply(newHeading)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authStatus = manager.authorizationStatus
        if authStatus == .authorizedWhenInUse || authStatus == .authorizedAlways {
            startUpdates()
        }
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { true }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
