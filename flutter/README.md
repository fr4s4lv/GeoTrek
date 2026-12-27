# GeoTrek Flutter (Android, Windows, macOS)

Clone Flutter dell'app iOS (cartella `GeoTrek/`, SwiftUI, che resta invariata).
Le cartelle di piattaforma (`android/`, `windows/`, `macos/`) vengono generate dal workflow
`.github/workflows/build-flutter.yml` con `flutter create`; il codice è in `lib/`.

Gli strumenti che richiedono sensori assenti sul dispositivo restano visibili ma disattivati.
Stato del porting: vedi il file `PORTING.md`.
