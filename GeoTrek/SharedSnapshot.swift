import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Istantanea dei dati principali, condivisa con il widget tramite App Group.
/// Il widget funziona solo se nel progetto è attivo l'App Group `group.com.example.GeoTrek`
/// (vedi Extras/LEGGIMI-Widget-e-Test.md). Senza App Group l'app funziona comunque normalmente.
struct SharedSnapshot: Codable, Equatable {
    var altitude: Double?
    var pressure: Double?        // hPa, ridotta al livello del mare se disponibile
    var heading: Double?
    var place: String?
    var updated: Date

    static let groupID = "group.com.example.GeoTrek"
    static let key = "snapshot"

    static func load() -> SharedSnapshot? {
        guard let d = UserDefaults(suiteName: groupID)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SharedSnapshot.self, from: d)
    }

    func save() {
        guard let defaults = UserDefaults(suiteName: SharedSnapshot.groupID),
              let d = try? JSONEncoder().encode(self) else { return }
        defaults.set(d, forKey: SharedSnapshot.key)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
