import Foundation
import CoreLocation
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Tipo dei file GPX (se il sistema non lo conosce si ripiega su XML).
    static let gpxFile: UTType = UTType(filenameExtension: "gpx", conformingTo: .xml) ?? .xml
}

/// File GPX pronto da condividere dal foglio di condivisione.
struct GPXDocument: Transferable {
    let fileName: String
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .gpxFile) { doc in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(doc.fileName)
            try doc.text.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

enum GPX {
    // MARK: Esportazione

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func fileName(for track: Track) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = track.name.components(separatedBy: bad).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (cleaned.isEmpty ? "percorso" : cleaned) + ".gpx"
    }

    static func document(for track: Track) -> GPXDocument {
        GPXDocument(fileName: fileName(for: track), text: export(track))
    }

    static func export(_ track: Track) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        out += "<gpx version=\"1.1\" creator=\"GeoTrek\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
        out += "  <metadata><name>\(escape(track.name))</name><time>\(iso.string(from: track.startDate))</time></metadata>\n"
        out += "  <trk>\n    <name>\(escape(track.name))</name>\n    <trkseg>\n"
        for p in track.points {
            out += "      <trkpt lat=\"" + String(format: "%.7f", p.lat) + "\" lon=\"" + String(format: "%.7f", p.lon) + "\">"
            out += "<ele>" + String(format: "%.1f", p.alt) + "</ele>"
            if p.t > 0 {
                out += "<time>\(iso.string(from: Date(timeIntervalSince1970: p.t)))</time>"
            }
            out += "</trkpt>\n"
        }
        out += "    </trkseg>\n  </trk>\n</gpx>\n"
        return out
    }

    // MARK: Importazione

    private final class Parser: NSObject, XMLParserDelegate {
        var points: [TrackPoint] = []
        var name: String?
        private var path: [String] = []
        private var text = ""
        private var lat: Double?
        private var lon: Double?
        private var ele = 0.0
        private var time: Double = 0
        private let iso = ISO8601DateFormatter()
        private let isoFraction = ISO8601DateFormatter()

        override init() {
            super.init()
            iso.formatOptions = [.withInternetDateTime]
            isoFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            path.append(elementName)
            text = ""
            if elementName == "trkpt" || elementName == "rtept" {
                lat = Double(attributeDict["lat"] ?? "")
                lon = Double(attributeDict["lon"] ?? "")
                ele = 0
                time = 0
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            switch elementName {
            case "ele":
                ele = Double(value) ?? 0
            case "time":
                if path.contains("trkpt") || path.contains("rtept") {
                    if let d = iso.date(from: value) ?? isoFraction.date(from: value) {
                        time = d.timeIntervalSince1970
                    }
                }
            case "name":
                if name == nil, !value.isEmpty, path.contains("trk") || path.contains("rte") || path.contains("Placemark") {
                    name = value
                }
            case "coordinates":
                // KML: «lon,lat,quota» separati da spazi; solo le linee (non i singoli luoghi)
                if path.contains("LineString") || path.contains("LinearRing") {
                    for token in value.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" || $0 == "\r" }) {
                        let parts = token.split(separator: ",")
                        if parts.count >= 2, let lo = Double(parts[0]), let la = Double(parts[1]) {
                            let el = parts.count > 2 ? (Double(parts[2]) ?? 0) : 0
                            points.append(TrackPoint(lat: la, lon: lo, alt: el, t: 0, speed: 0))
                        }
                    }
                }
            case "gx:coord":
                // KML esteso (Google): «lon lat quota»
                let parts = value.split(separator: " ")
                if parts.count >= 2, let lo = Double(parts[0]), let la = Double(parts[1]) {
                    let el = parts.count > 2 ? (Double(parts[2]) ?? 0) : 0
                    points.append(TrackPoint(lat: la, lon: lo, alt: el, t: 0, speed: 0))
                }
            case "trkpt", "rtept":
                if let la = lat, let lo = lon {
                    points.append(TrackPoint(lat: la, lon: lo, alt: ele, t: time, speed: 0))
                }
            default:
                break
            }
            if !path.isEmpty { path.removeLast() }
            text = ""
        }
    }

    /// GeoJSON: LineString e MultiLineString (anche dentro Feature e FeatureCollection).
    private static func geoJSONPoints(_ data: Data) -> (points: [TrackPoint], name: String?) {
        guard let root = try? JSONSerialization.jsonObject(with: data) else { return ([], nil) }
        var pts: [TrackPoint] = []
        var name: String?
        func line(_ coords: [Any]) {
            for c in coords {
                if let a = c as? [Double], a.count >= 2 {
                    pts.append(TrackPoint(lat: a[1], lon: a[0], alt: a.count > 2 ? a[2] : 0, t: 0, speed: 0))
                }
            }
        }
        func visit(_ obj: Any) {
            guard let d = obj as? [String: Any] else { return }
            switch d["type"] as? String {
            case "FeatureCollection":
                (d["features"] as? [Any])?.forEach(visit)
            case "Feature":
                if name == nil, let p = d["properties"] as? [String: Any], let n = p["name"] as? String { name = n }
                if let g = d["geometry"] { visit(g) }
            case "LineString":
                line(d["coordinates"] as? [Any] ?? [])
            case "MultiLineString":
                for part in d["coordinates"] as? [[Any]] ?? [] { line(part) }
            default:
                break
            }
        }
        visit(root)
        return (pts, name)
    }

    /// Legge un file GPX, KML o GeoJSON e ne ricava un percorso con statistiche. Nil se non contiene punti.
    static func parse(_ data: Data, fallbackName: String) -> Track? {
        let parser = Parser()
        let firstByte = data.first(where: { $0 != 0x20 && $0 != 0x0A && $0 != 0x0D && $0 != 0x09 && $0 != 0xEF && $0 != 0xBB && $0 != 0xBF })
        if firstByte == UInt8(ascii: "{") {
            let g = geoJSONPoints(data)
            parser.points = g.points
            parser.name = g.name
        } else {
            let xml = XMLParser(data: data)
            xml.delegate = parser
            _ = xml.parse()
        }
        var pts = parser.points
        guard pts.count >= 2 else { return nil }

        var distance = 0.0
        var ascent = 0.0
        var descent = 0.0
        var maxSpeed = 0.0
        var reference = pts[0].alt
        for i in 1..<pts.count {
            let a = CLLocation(latitude: pts[i - 1].lat, longitude: pts[i - 1].lon)
            let b = CLLocation(latitude: pts[i].lat, longitude: pts[i].lon)
            let d = b.distance(from: a)
            distance += d
            let dt = pts[i].t - pts[i - 1].t
            if dt > 0 {
                let v = d / dt
                if v < 60 {
                    pts[i].speed = v
                    maxSpeed = max(maxSpeed, v)
                }
            }
            let delta = pts[i].alt - reference
            if delta > 3 {
                ascent += delta
                reference = pts[i].alt
            } else if delta < -3 {
                descent += -delta
                reference = pts[i].alt
            }
        }
        let first = pts.first(where: { $0.t > 0 })?.t
        let last = pts.last(where: { $0.t > 0 })?.t
        let duration = (first != nil && last != nil) ? max(0, last! - first!) : 0
        let start = first.map { Date(timeIntervalSince1970: $0) } ?? Date()
        let title = parser.name ?? fallbackName
        return Track(name: title, startDate: start, duration: duration, distance: distance,
                     ascent: ascent, descent: descent, maxSpeed: maxSpeed, points: pts)
    }
}
