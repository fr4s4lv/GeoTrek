import Foundation
import SwiftData

/// Un punto salvato per poterlo ritrovare.
@Model
final class SavedPlace {
    var name: String
    var note: String
    var latitude: Double
    var longitude: Double
    var altitude: Double
    var date: Date

    init(name: String, note: String = "", latitude: Double, longitude: Double, altitude: Double, date: Date = .now) {
        self.name = name
        self.note = note
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.date = date
    }
}

/// Una rilevazione registrata nella cronologia.
@Model
final class LogEntry {
    var latitude: Double
    var longitude: Double
    var altitude: Double
    var pressure: Double?
    var heading: Double?
    var note: String
    var date: Date

    init(latitude: Double, longitude: Double, altitude: Double, pressure: Double? = nil, heading: Double? = nil, note: String = "", date: Date = .now) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.pressure = pressure
        self.heading = heading
        self.note = note
        self.date = date
    }
}

/// Un punto di un percorso registrato.
struct TrackPoint: Codable {
    var lat: Double
    var lon: Double
    var alt: Double
    var t: Double        // secondi dal 1970
    var speed: Double    // m/s
}

/// Un percorso salvato.
@Model
final class Track {
    var name: String
    var startDate: Date
    var duration: Double
    var distance: Double
    var ascent: Double
    var descent: Double
    var maxSpeed: Double
    var pointsData: Data

    init(name: String, startDate: Date, duration: Double, distance: Double, ascent: Double, descent: Double, maxSpeed: Double, points: [TrackPoint]) {
        self.name = name
        self.startDate = startDate
        self.duration = duration
        self.distance = distance
        self.ascent = ascent
        self.descent = descent
        self.maxSpeed = maxSpeed
        self.pointsData = (try? JSONEncoder().encode(points)) ?? Data()
    }

    var points: [TrackPoint] {
        (try? JSONDecoder().decode([TrackPoint].self, from: pointsData)) ?? []
    }
}
