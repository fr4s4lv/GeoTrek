import SwiftUI
import UIKit
import CoreLocation

/// Schermata di emergenza: posizione precisa pronta da dettare o inviare ai soccorsi.
struct EmergencyView: View {
    @EnvironmentObject private var sensors: SensorManager
    @State private var copied = false

    private func message(_ l: CLLocation) -> String {
        let lat = l.coordinate.latitude
        let lon = l.coordinate.longitude
        var text = "AIUTO – la mia posizione (GeoTrek)\n"
        text += "Coordinate: " + Geo.plain(lat, lon) + "\n"
        text += "UTM: " + CoordFormats.utmString(lat: lat, lon: lon) + "\n"
        text += "Plus Code: " + CoordFormats.plusCode(lat: lat, lon: lon) + "\n"
        if let alt = sensors.bestAltitude {
            text += "Quota: \(Geo.number(alt)) m\n"
        }
        text += "Precisione: ±\(Geo.number(l.horizontalAccuracy)) m\n"
        text += "Ora: " + Date().formatted(date: .abbreviated, time: .standard) + "\n"
        text += CoordFormats.mapsLink(lat: lat, lon: lon)
        return text
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                callCard
                if let l = sensors.location {
                    positionCard(l)
                    shareCard(l)
                } else {
                    Text("In attesa del segnale GPS: all'aperto, con il cielo libero, arriva in pochi secondi.")
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 20)
                }
                signalsCard
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Emergenza")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var callCard: some View {
        VStack(spacing: 10) {
            Link(destination: URL(string: "tel://112")!) {
                Label("Chiama il 112", systemImage: "phone.fill")
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Theme.signal, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .foregroundStyle(.white)
            }
            Text("Numero unico di emergenza europeo. In Italia il soccorso alpino si attiva col 112 (o il 118). Se non c'è campo, il 112 funziona anche con la rete di un altro operatore.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func positionCard(_ l: CLLocation) -> some View {
        let lat = l.coordinate.latitude
        let lon = l.coordinate.longitude
        return VStack(alignment: .leading, spacing: 8) {
            Text("La tua posizione").font(.footnote).foregroundStyle(.secondary)
            Text(Geo.latString(lat, format: 0))
                .font(.system(.title3, design: .monospaced, weight: .semibold))
            Text(Geo.lonString(lon, format: 0))
                .font(.system(.title3, design: .monospaced, weight: .semibold))
            Text("UTM  " + CoordFormats.utmString(lat: lat, lon: lon))
                .font(.system(.footnote, design: .monospaced))
            Text("Plus Code  " + CoordFormats.plusCode(lat: lat, lon: lon))
                .font(.system(.footnote, design: .monospaced))
            HStack {
                if let alt = sensors.bestAltitude {
                    Text("Quota \(Geo.number(alt)) m")
                }
                Spacer()
                Text("Precisione ±\(Geo.number(l.horizontalAccuracy)) m")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if l.horizontalAccuracy > 50 {
                Label("Segnale GPS impreciso: se puoi, spostati allo scoperto.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.signal)
            }
        }
        .card()
    }

    private func shareCard(_ l: CLLocation) -> some View {
        let text = message(l)
        return VStack(spacing: 10) {
            ShareLink(item: text) {
                Label("Invia la posizione (messaggio, WhatsApp…)", systemImage: "paperplane.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.brass)
            Button {
                UIPasteboard.general.string = text
                copied = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } label: {
                Label(copied ? "Testo copiato" : "Copia il testo", systemImage: copied ? "checkmark" : "doc.on.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .controlSize(.large)
        .card()
    }

    private var signalsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Segnale di soccorso alpino").font(.footnote).foregroundStyle(.secondary)
            Text("Sei segnali al minuto, con voce, fischietto o luce (uno ogni dieci secondi), poi un minuto di pausa. La risposta dei soccorritori è di tre segnali al minuto. Ripeti finché non arrivano.")
                .font(.subheadline)
            Text("Resta fermo e visibile, copriti, e se hai campo tieni il telefono con la batteria al risparmio: la posizione resta comunque a portata di mano qui.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }
}
