import SwiftUI
import SwiftData
import MapKit
import CoreLocation

struct PlacesView: View {
    @Query(sort: \SavedPlace.date, order: .reverse) private var places: [SavedPlace]
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var sensors: SensorManager

    var body: some View {
        NavigationStack {
            List {
                ForEach(places) { place in
                    NavigationLink {
                        PlaceDetailView(place: place)
                    } label: {
                        row(place)
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(places[index]) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .overlay {
                if places.isEmpty {
                    ContentUnavailableView("Nessun punto salvato",
                                           systemImage: "mappin.slash",
                                           description: Text("Dalla Home tocca Salva posizione per segnare un punto e ritrovarlo più tardi."))
                }
            }
            .navigationTitle("Punti salvati")
            .toolbar { if !places.isEmpty { EditButton() } }
        }
    }

    private func row(_ place: SavedPlace) -> some View {
        HStack {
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

struct PlaceDetailView: View {
    @Bindable var place: SavedPlace
    @EnvironmentObject private var sensors: SensorManager

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
    }

    var body: some View {
        Form {
            Section { guide }

            Section("Dettagli") {
                TextField("Nome", text: $place.name)
                TextField("Nota", text: $place.note, axis: .vertical)
                LabeledContent("Salvato il", value: place.date.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Latitudine", value: Geo.latString(place.latitude, format: 0))
                LabeledContent("Longitudine", value: Geo.lonString(place.longitude, format: 0))
                LabeledContent("Altitudine", value: "\(Geo.number(place.altitude)) m")
            }

            Section {
                Map(initialPosition: .region(MKCoordinateRegion(center: coordinate,
                                                                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)))) {
                    Marker(place.name, coordinate: coordinate)
                    UserAnnotation()
                }
                .mapStyle(.hybrid)
                .frame(height: 220)
                .listRowInsets(EdgeInsets())
            }

            Section {
                Button("Apri in Mappe") {
                    let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
                    item.name = place.name
                    item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
                }
                Button("Copia coordinate") {
                    UIPasteboard.general.string = Geo.plain(place.latitude, place.longitude)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Freccia che indica la direzione del punto, distanza e dislivello.
    @ViewBuilder
    private var guide: some View {
        if let l = sensors.location {
            let target = CLLocation(latitude: place.latitude, longitude: place.longitude)
            let distance = l.distance(from: target)
            let bearing = Geo.bearing(from: l.coordinate, to: coordinate)
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color.white.opacity(0.06))
                    Circle().strokeBorder(Theme.brass.opacity(0.6), lineWidth: 2)
                    HandShape(length: 0.78, width: 0.14, tail: 0.1)
                        .fill(Theme.signal)
                        .rotationEffect(.degrees(bearing - sensors.headingUnwrapped))
                        .animation(.easeOut(duration: 0.25), value: sensors.headingUnwrapped)
                    CenterCap(size: 14)
                }
                .frame(width: 150, height: 150)

                Text(Geo.distanceString(distance))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()

                if let here = sensors.bestAltitude {
                    let diff = place.altitude - here
                    if abs(diff) < 1 {
                        Text("Alla stessa quota").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text("\(Geo.number(abs(diff))) m \(diff > 0 ? "più in alto" : "più in basso")")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        } else {
            Text("In attesa del segnale GPS…")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }
}
