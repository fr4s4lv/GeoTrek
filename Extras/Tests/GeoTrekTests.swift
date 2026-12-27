import XCTest
@testable import GeoTrek

final class GeoTrekTests: XCTestCase {

    func testNormalizedAngles() {
        XCTAssertEqual(Geo.normalized(-90), 270, accuracy: 1e-9)
        XCTAssertEqual(Geo.normalized(370), 10, accuracy: 1e-9)
        XCTAssertEqual(Geo.normalized(360), 0, accuracy: 1e-9)
    }

    func testCardinalPoints() {
        XCTAssertEqual(Geo.cardinal(0), "N")
        XCTAssertEqual(Geo.cardinal(90), "E")
        XCTAssertEqual(Geo.cardinal(180), "S")
        XCTAssertEqual(Geo.cardinal(270), "O")
        XCTAssertEqual(Geo.cardinal(359), "N")
    }

    func testDistanceString() {
        XCTAssertEqual(Geo.distanceString(500), "500 m")
        XCTAssertTrue(Geo.distanceString(2500).hasSuffix("km"))
    }

    func testUTMRome() throws {
        // Roma (Colosseo): zona 33T, circa 291 000 E, 4 640 000 N
        let u = try XCTUnwrap(CoordFormats.utm(lat: 41.8902, lon: 12.4922))
        XCTAssertEqual(u.zone, 33)
        XCTAssertEqual(u.band, "T")
        XCTAssertEqual(u.easting, 291_800, accuracy: 3_000)
        XCTAssertEqual(u.northing, 4_640_500, accuracy: 3_000)
    }

    func testUTMOutOfRange() {
        XCTAssertNil(CoordFormats.utm(lat: 88, lon: 0))
    }

    func testMaidenhead() {
        XCTAssertEqual(CoordFormats.maidenhead(lat: 41.8902, lon: 12.4922).prefix(4), "JN61")
    }

    func testPlusCode() {
        // Il codice ha 8 caratteri, il "+" e 2 caratteri dopo.
        let code = CoordFormats.plusCode(lat: 41.8902, lon: 12.4922)
        XCTAssertEqual(code.count, 11)
        XCTAssertEqual(code.prefix(4), "8FHV")
    }

    func testEaster2025() {
        let e = AlmanacCalc.easter(year: 2025)
        XCTAssertEqual(e.month, 4)
        XCTAssertEqual(e.day, 20)
    }

    func testEaster2026() {
        let e = AlmanacCalc.easter(year: 2026)
        XCTAssertEqual(e.month, 4)
        XCTAssertEqual(e.day, 5)
    }

    func testMoonFullOnKnownDate() {
        // Luna piena del 12 novembre 2025, circa 13:00 UTC
        let d = ISO8601DateFormatter().date(from: "2025-11-12T13:00:00Z")!
        let s = MoonMath.state(d)
        XCTAssertGreaterThan(s.illumination, 0.97)
    }

    func testMoonNewOnKnownDate() {
        // Luna nuova del 20 ottobre 2025, circa 14:00 UTC
        let d = ISO8601DateFormatter().date(from: "2025-10-21T14:00:00Z")!
        XCTAssertLessThan(MoonMath.state(d).illumination, 0.03)
    }

    private func convert(_ cat: UnitCategory, _ v: Double, from: String, to: String) throws -> Double {
        let a = try XCTUnwrap(cat.units.first { $0.id == from })
        let b = try XCTUnwrap(cat.units.first { $0.id == to })
        return b.fromBase(a.toBase(v))
    }

    func testLengthConversion() throws {
        XCTAssertEqual(try convert(UnitCatalog.length, 1, from: "km", to: "m"), 1000, accuracy: 1e-9)
        XCTAssertEqual(try convert(UnitCatalog.length, 1, from: "mi", to: "m"), 1609.344, accuracy: 1e-6)
    }

    func testTemperatureConversion() throws {
        XCTAssertEqual(try convert(UnitCatalog.temperature, 100, from: "c", to: "f"), 212, accuracy: 1e-6)
        XCTAssertEqual(try convert(UnitCatalog.temperature, 0, from: "c", to: "k"), 273.15, accuracy: 1e-9)
    }

    func testPressureConversion() throws {
        XCTAssertEqual(try convert(UnitCatalog.pressure, 1013.25, from: "hpa", to: "bar"), 1.01325, accuracy: 1e-6)
    }

    func testSnapshotCodable() throws {
        let s = SharedSnapshot(altitude: 100, pressure: 1010, heading: 90, place: "Roma", updated: Date(timeIntervalSince1970: 0))
        let d = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(SharedSnapshot.self, from: d), s)
    }

    func testPlaceInfoCodable() throws {
        var p = PlaceInfo(); p.locality = "Roma"; p.region = "Lazio"
        let d = try JSONEncoder().encode(p)
        XCTAssertEqual(try JSONDecoder().decode(PlaceInfo.self, from: d).locality, "Roma")
    }
}
