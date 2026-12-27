import SwiftUI

/// Pagina di ingresso del planetario: la mappa del cielo a schermo intero,
/// orientata con bussola, giroscopio e GPS (come tenendo premuto l'astrolabio).
struct PlanetariumView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var motion: MotionManager
    @State private var date = Date()
    @State private var live = true
    @State private var show = false

    private var lat: Double { sensors.location?.coordinate.latitude ?? 45.0 }
    private var lon: Double { sensors.location?.coordinate.longitude ?? 9.0 }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "moon.stars")
                    .font(.system(size: 54))
                    .foregroundStyle(Theme.brass)
                    .padding(.top, 8)
                Text("Planetario")
                    .font(.title2.weight(.semibold))
                Text("Tieni il telefono alzato come una finestra sul cielo: la mappa segue la bussola, il giroscopio e la tua posizione. Vedi stelle, costellazioni, pianeti, Luna e Via Lattea esattamente dove sono sopra di te.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button {
                    date = Date()
                    live = true
                    show = true
                } label: {
                    Label("Apri il planetario", systemImage: "sparkles")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.brass)

                VStack(alignment: .leading, spacing: 10) {
                    tip("hand.draw", "Trascina per guardarti attorno, pizzica per zoomare.")
                    tip("slider.horizontal.3", "Dal pannello in alto scegli cosa mostrare: nomi, linee, asterismi, Via Lattea e immagini delle costellazioni (tutte o solo al puntamento).")
                    tip("clock", "Con i pulsanti in basso puoi cambiare data e ora e vedere il cielo di qualsiasi momento.")
                    tip("circle.hexagongrid", "Dall'astrolabio puoi arrivarci anche tenendo premuto sul disco.")
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Planetario")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
        .task { await SkyDataLoader.shared.bootstrap() }
        .fullScreenCover(isPresented: $show) {
            SkyMapView(lat: lat, lon: lon, date: $date, live: $live)
        }
    }

    private func tip(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.brass)
                .frame(width: 26)
            Text(text).font(.footnote)
        }
    }
}
