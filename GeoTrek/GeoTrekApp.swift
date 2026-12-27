import SwiftUI
import SwiftData

@main
struct GeoTrekApp: App {
    @StateObject private var sensors = SensorManager()
    @StateObject private var motion = MotionManager()
    @StateObject private var whereAmI = PlaceService()
    @StateObject private var weather = WeatherService()
    @StateObject private var distance = DistanceTracker()
    @StateObject private var recorder = TrackRecorder()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(sensors)
                .environmentObject(motion)
                .environmentObject(whereAmI)
                .environmentObject(weather)
                .environmentObject(distance)
                .environmentObject(recorder)
                .preferredColorScheme(.dark)
                .onAppear {
                    sensors.start()
                    whereAmI.connect(sensors)
                    distance.connect(sensors)
                    recorder.connect(sensors)
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { writeSnapshot() }
        }
        .modelContainer(for: [SavedPlace.self, LogEntry.self, Track.self])
    }

    /// Salva i dati per il widget quando l'app va in secondo piano.
    private func writeSnapshot() {
        guard let loc = sensors.location else { return }
        SharedSnapshot(
            altitude: loc.verticalAccuracy >= 0 ? loc.altitude : nil,
            pressure: weather.pressureMSL ?? sensors.pressure,
            heading: sensors.hasHeading ? sensors.heading : nil,
            place: whereAmI.info?.locality ?? whereAmI.info?.subLocality,
            updated: Date()
        ).save()
    }
}
