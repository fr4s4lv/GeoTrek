import SwiftUI
import SwiftData
import CoreLocation

/// Salvataggio rapido di un punto, senza chiedere il nome.
enum QuickPlace {
    @discardableResult
    static func save(context: ModelContext, sensors: SensorManager) -> Bool {
        guard let l = sensors.location else { return false }
        let name = "Punto del " + Date.now.formatted(date: .abbreviated, time: .shortened)
        let place = SavedPlace(name: name,
                               latitude: l.coordinate.latitude,
                               longitude: l.coordinate.longitude,
                               altitude: sensors.bestAltitude ?? l.altitude)
        context.insert(place)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        return true
    }
}

// MARK: - Strumento «Ritrova»

struct FindHubView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.modelContext) private var context
    @State private var message: String?

    var body: some View {
        List {
            Section {
                Button {
                    let ok = QuickPlace.save(context: context, sensors: sensors)
                    message = ok ? "Punto salvato: lo trovi in «Torna a una posizione»." : "Posizione non ancora disponibile."
                } label: {
                    Label("Segna qui dove ti trovi", systemImage: "mappin.circle.fill")
                        .font(.headline)
                }
                .tint(Theme.brass)
            } footer: {
                Text(message ?? "Salva subito la posizione attuale (l'auto, il rifugio, un bivio) per ritrovarla più tardi.")
            }

            Section {
                NavigationLink {
                    FindPlacesView()
                } label: {
                    option("Torna a una posizione", "Guida con freccia e distanza verso un punto salvato", "location.north.circle.fill")
                }
                NavigationLink {
                    FindPhotoView()
                } label: {
                    option("Da una foto o da Google Maps", "Scegli una foto dalla galleria o incolla un link e tornaci", "photo.on.rectangle.angled")
                }
                NavigationLink {
                    BacktrackPickerView()
                } label: {
                    option("Torna indietro", "Ripercorri a ritroso un percorso registrato", "arrow.uturn.backward.circle.fill")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Ritrova")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func option(_ title: String, _ detail: String, _ symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Theme.brass)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Elenco dei punti, dal più vicino

struct FindPlacesView: View {
    @Query(sort: \SavedPlace.date, order: .reverse) private var places: [SavedPlace]
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var sensors: SensorManager

    private func distance(_ place: SavedPlace) -> Double? {
        guard let l = sensors.location else { return nil }
        return l.distance(from: CLLocation(latitude: place.latitude, longitude: place.longitude))
    }

    private var sorted: [SavedPlace] {
        guard sensors.location != nil else { return places }
        return places.sorted { (distance($0) ?? .infinity) < (distance($1) ?? .infinity) }
    }

    var body: some View {
        List {
            ForEach(sorted) { place in
                NavigationLink {
                    PlaceDetailView(place: place)
                } label: {
                    PlaceRow(place: place)
                }
                .listRowBackground(Color.white.opacity(0.05))
            }
            .onDelete { offsets in
                let list = sorted
                for index in offsets { context.delete(list[index]) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .overlay {
            if places.isEmpty {
                ContentUnavailableView("Nessun punto salvato",
                                       systemImage: "mappin.slash",
                                       description: Text("Dalla Home tocca Salva posizione, oppure «Segna qui» nello strumento Ritrova."))
            }
        }
        .navigationTitle("Torna a una posizione")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    QuickPlace.save(context: context, sensors: sensors)
                } label: {
                    Label("Segna qui", systemImage: "mappin.circle.fill")
                }
            }
        }
    }
}

/// Riga con nome, distanza e una piccola freccia che punta al luogo.
struct PlaceRow: View {
    let place: SavedPlace
    @EnvironmentObject private var sensors: SensorManager

    var body: some View {
        HStack(spacing: 12) {
            if let l = sensors.location {
                let bearing = Geo.bearing(from: l.coordinate,
                                          to: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
                Image(systemName: "location.north.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.signal)
                    .rotationEffect(.degrees(bearing - sensors.headingUnwrapped))
                    .frame(width: 30)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(place.name).font(.headline)
                Text(place.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let l = sensors.location {
                let d = l.distance(from: CLLocation(latitude: place.latitude, longitude: place.longitude))
                Text(Geo.distanceString(d))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.brass)
            }
        }
    }
}
