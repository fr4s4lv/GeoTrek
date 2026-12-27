import SwiftUI
import SwiftData

// MARK: - Schermo sempre acceso negli strumenti

/// Impedisce lo spegnimento dello schermo finché lo strumento è aperto (si disattiva in Impostazioni).
struct KeepScreenAwake: ViewModifier {
    @AppStorage("keepScreenAwake") private var enabled = true

    func body(content: Content) -> some View {
        content
            .onAppear { UIApplication.shared.isIdleTimerDisabled = enabled }
            .onChange(of: enabled) { _, new in UIApplication.shared.isIdleTimerDisabled = new }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

extension View {
    func keepScreenAwake() -> some View { modifier(KeepScreenAwake()) }
}

// MARK: - Impostazioni

struct SettingsView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("coordFormat") private var coordFormat = 0
    @AppStorage("backgroundTracking") private var background = true
    @AppStorage("keepScreenAwake") private var keepAwake = true
    @State private var confirmDelete = false
    @State private var deleted = false

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Nord geografico (invece del magnetico)", isOn: $sensors.useTrueNorth)
                    Picker("Formato delle coordinate", selection: $coordFormat) {
                        Text("Decimali").tag(0)
                        Text("Gradi, primi e secondi").tag(1)
                    }
                } header: {
                    Text("Bussola e posizione")
                } footer: {
                    Text("Il nord geografico tiene conto della declinazione magnetica del luogo in cui ti trovi.")
                }

                Section {
                    Toggle("Schermo sempre acceso negli strumenti", isOn: $keepAwake)
                    Toggle("Il percorso registra anche a schermo spento", isOn: $background)
                } header: {
                    Text("Uso")
                } footer: {
                    Text("Lo schermo resta acceso mentre sono aperti bussola, altimetro, barometro, livella, inclinometro e tachimetro. La registrazione in background consuma più batteria.")
                }

                Section {
                    NavigationLink {
                        CreditsView()
                    } label: {
                        Label("Crediti e licenze", systemImage: "text.book.closed")
                    }
                    LabeledContent("Versione", value: version)
                } header: {
                    Text("Informazioni")
                }

                Section {
                    Text("GeoTrek non ha account e non raccoglie dati personali. Posizioni, percorsi e cronologia restano sul tuo dispositivo. Per ricavare il nome del luogo la posizione viene inviata al servizio di Apple; per la pressione sul livello del mare le coordinate vanno a Open-Meteo. Le foto degli oggetti celesti si scaricano da Wikipedia senza inviare dati personali.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Privacy")
                }

                Section {
                    Button("Elimina punti, cronologia e percorsi", role: .destructive) {
                        confirmDelete = true
                    }
                } header: {
                    Text("Dati")
                } footer: {
                    Text(deleted ? "Dati eliminati." : "Cancella tutto ciò che hai salvato nell'app. L'operazione non si può annullare.")
                }
            }
            .navigationTitle("Impostazioni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
            .confirmationDialog("Eliminare tutti i punti salvati, la cronologia e i percorsi?",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Elimina tutto", role: .destructive) {
                    try? context.delete(model: SavedPlace.self)
                    try? context.delete(model: LogEntry.self)
                    try? context.delete(model: Track.self)
                    try? context.save()
                    deleted = true
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                }
                Button("Annulla", role: .cancel) {}
            }
        }
    }
}

// MARK: - Crediti e licenze

struct CreditsView: View {
    private struct Credit: Identifiable {
        let id = UUID()
        let title: String
        let author: String
        let license: String
        var url: String? = nil
    }

    private let credits: [Credit] = [
        Credit(title: "Carte delle costellazioni",
               author: "IAU e Sky & Telescope (Roger Sinnott, Rick Fienberg); figure di Alan MacRobert. Distribuite da NSF NOIRLab (progetto 88 Constellations).",
               license: "Creative Commons Attribuzione 4.0 (CC BY 4.0)",
               url: "https://noirlab.edu/public/education/constellations/"),
        Credit(title: "Fotografie delle costellazioni",
               author: "E. Slawik/NOIRLab/NSF/AURA/M. Zamani.",
               license: "Creative Commons Attribuzione 4.0 (CC BY 4.0)",
               url: "https://noirlab.edu/public/copyright/"),
        Credit(title: "Incisioni di Hevelius",
               author: "Johannes Hevelius, Firmamentum Sobiescianum (1690). Immagini da NASA's Universe of Learning, progetto di NASA, STScI, Caltech/IPAC, CfA e JPL. Questo materiale non implica l'approvazione di NASA o STScI.",
               license: "Pubblico dominio; si cita NASA e Universe of Learning",
               url: "https://universe-of-learning.org/contents/products/hevelius-images"),
        Credit(title: "Hevelius sul planetario",
               author: "Immagini di Hevelius del U.S. Naval Observatory e dello Space Telescope Science Institute, ripulite e ancorate alle stelle da Mark Crossley per Stellarium (skyculture «Hevelius»).",
               license: "Pubblico dominio (opera del 1690); elaborazione per Stellarium"),
        Credit(title: "Carte delle stelle doppie e variabili",
               author: "Roberto Mura, «Guida alle costellazioni – Carte delle stelle doppie e variabili» (2019): ritagli per costellazione.",
               license: "Creative Commons Attribuzione-Condividi allo stesso modo 4.0 (CC BY-SA 4.0)"),
        Credit(title: "Superficie e rilievi della Luna",
               author: "NASA Scientific Visualization Studio e NASA Moon Trek (mosaico LRO WAC).",
               license: "Materiale NASA, di uso libero con citazione della fonte",
               url: "https://trek.nasa.gov/moon/"),
        Credit(title: "Nomi dei crateri e delle formazioni lunari",
               author: "Gazetteer of Planetary Nomenclature (IAU Working Group for Planetary System Nomenclature, USGS Astrogeology).",
               license: "Dati pubblici IAU/USGS",
               url: "https://planetarynames.wr.usgs.gov/"),
        Credit(title: "Mappe del cielo e cataloghi",
               author: "Confini delle costellazioni IAU e dati stellari dal progetto d3-celestial di Olaf Frohn (stelle dal catalogo Hipparcos, ESA). Nomi propri delle stelle: IAU Working Group on Star Names.",
               license: "BSD 3-Clause (d3-celestial); dati astronomici pubblici",
               url: "https://github.com/ofrohn/d3-celestial"),
        Credit(title: "Illustrazioni delle costellazioni",
               author: "Tavole in stile atlante celeste create con Gemini (Google) e adattate per GeoTrek.",
               license: "Uso nell'app"),
        Credit(title: "Foto degli oggetti celesti e «Accadde oggi»",
               author: "Wikipedia in italiano e Wikimedia Commons. Gli autori e le licenze delle singole immagini sono nella pagina collegata alla foto.",
               license: "In prevalenza CC BY-SA e pubblico dominio",
               url: "https://it.wikipedia.org/"),
        Credit(title: "Pressione sul livello del mare",
               author: "Dati meteorologici di Open-Meteo.com.",
               license: "Creative Commons Attribuzione 4.0 (CC BY 4.0)",
               url: "https://open-meteo.com/"),
        Credit(title: "Santo del giorno",
               author: "Calendario Romano Generale e Martirologio Romano.",
               license: "Dati liturgici di uso pubblico")
    ]

    var body: some View {
        List {
            Section {
                Text("GeoTrek usa materiali di altri autori. Grazie a chi li ha realizzati e resi disponibili. La citazione di un'istituzione non significa che essa approvi GeoTrek.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(credits) { c in
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(c.title).font(.headline)
                        Text(c.author).font(.subheadline)
                        Text("Licenza: \(c.license)").font(.caption).foregroundStyle(Theme.brass)
                        if let u = c.url, let url = URL(string: u) {
                            Link("Apri la fonte", destination: url).font(.caption)
                        }
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle("Crediti e licenze")
        .navigationBarTitleDisplayMode(.inline)
    }
}
