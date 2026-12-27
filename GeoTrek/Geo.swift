import Foundation
import CoreLocation

enum Geo {
    static func normalized(_ degrees: Double) -> Double {
        let v = degrees.truncatingRemainder(dividingBy: 360)
        return v < 0 ? v + 360 : v
    }

    static func cardinal(_ degrees: Double) -> String {
        let names = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
        let d = normalized(degrees)
        let i = Int((d + 22.5).truncatingRemainder(dividingBy: 360) / 45)
        return names[max(0, min(7, i))]
    }

    /// Direzione (0–360°) da un punto a un altro.
    static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let theta = atan2(y, x) * 180 / .pi
        return normalized(theta)
    }

    static func number(_ value: Double, _ digits: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(digits)))
    }

    static func distanceString(_ meters: Double) -> String {
        if meters < 1000 { return "\(Int(meters.rounded())) m" }
        let km = meters / 1000
        return "\(number(km, km < 10 ? 2 : 1)) km"
    }

    private static func dms(_ value: Double, plus: String, minus: String) -> String {
        let hemi = value >= 0 ? plus : minus
        let v = abs(value)
        let d = Int(v)
        let mFull = (v - Double(d)) * 60
        let m = Int(mFull)
        let s = (mFull - Double(m)) * 60
        return "\(d)° \(String(format: "%02d", m))′ \(String(format: "%05.2f", s))″ \(hemi)"
    }

    /// format 0 = gradi decimali, 1 = gradi, primi, secondi
    static func latString(_ lat: Double, format: Int) -> String {
        if format == 1 { return dms(lat, plus: "N", minus: "S") }
        return "\(String(format: "%.5f", abs(lat)))° \(lat >= 0 ? "N" : "S")"
    }

    static func lonString(_ lon: Double, format: Int) -> String {
        if format == 1 { return dms(lon, plus: "E", minus: "O") }
        return "\(String(format: "%.5f", abs(lon)))° \(lon >= 0 ? "E" : "O")"
    }

    static func plain(_ lat: Double, _ lon: Double) -> String {
        "\(String(format: "%.6f", lat)), \(String(format: "%.6f", lon))"
    }
}
