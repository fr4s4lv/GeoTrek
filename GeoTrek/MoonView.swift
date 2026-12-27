import SwiftUI
import UIKit

// MARK: - Contenitore: Luna

struct MoonHubView: View {
    @StateObject private var store = MoonTextureStore()
    @State private var tab = 0
    @State private var focus: MoonFeature?

    var body: some View {
        VStack(spacing: 0) {
            Picker("Sezione", selection: $tab) {
                Text("Fasi").tag(0)
                Text("Mappa").tag(1)
                Text("Luoghi").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            switch tab {
            case 0: MoonPhaseTab()
            case 1: MoonMapTab(focus: $focus)
            default: MoonPlacesTab { feature in
                focus = feature
                tab = 1
            }
            }
        }
        .environmentObject(store)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Luna")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.bootstrap() }
    }
}

// MARK: - Fasi

struct MoonPhaseTab: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var store: MoonTextureStore
    @AppStorage("moonSouth") private var southern = false
    @State private var date = Date()
    @State private var live = true
    @State private var image: UIImage?
    @State private var events: [PhaseEvent] = []
    @State private var riseSet: RiseSet?
    @State private var calendar: [CalendarDay] = []
    @State private var showZoom = false
    @State private var zoomImage: UIImage?
    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    struct CalendarDay: Identifiable {
        let id: Int
        let date: Date
        let illumination: Double
        let image: UIImage?
    }

    private var lat: Double { sensors.location?.coordinate.latitude ?? 45.0 }
    private var lon: Double { sensors.location?.coordinate.longitude ?? 9.0 }

    var body: some View {
        let st = MoonMath.state(date)
        ScrollView {
            VStack(spacing: 16) {
                moonCard(st)
                infoCard(st)
                dateCard
                if !events.isEmpty { eventsCard }
                if !calendar.isEmpty { calendarCard }
                Text("Posizioni calcolate con formule semplificate (precisione di qualche minuto d'arco). La librazione, cioè il lieve ondeggiamento della Luna, non è simulata; l'immagine è la faccia centrata sul punto subterrestre medio.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .onReceive(timer) { _ in if live { date = Date() } }
        .fullScreenCover(isPresented: $showZoom) {
            NavigationStack {
                Group {
                    if let zoomImage {
                        ZoomableImageView(image: Image(uiImage: zoomImage), title: st.name, dark: true, ui: zoomImage)
                            .id(zoomImage.size.width)
                    } else {
                        ProgressView()
                    }
                }
                .background(Color.black.ignoresSafeArea())
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { showZoom = false } }
                }
            }
            .preferredColorScheme(.dark)
        }
        .task(id: renderKey(st)) {
            let smp = store.sampler
            let e = st.elongation
            let south = southern
            let img = await Task.detached(priority: .userInitiated) {
                MoonRenderer.phase(elongation: e, px: 560, sampler: smp, southern: south)
            }.value
            image = img
        }
        .task(id: dayKey) {
            let d = date
            let la = lat, lo = lon
            let ev = await Task.detached(priority: .utility) { MoonMath.upcoming(from: d, count: 8) }.value
            events = ev
            let rs = await Task.detached(priority: .utility) { Astro.riseSet("moon", date: d, lat: la, lon: lo) }.value
            riseSet = rs
        }
        .task(id: "\(dayKey)-\(southern)-\(store.loadedQuality?.rawValue ?? "p")") {
            let smp = store.sampler
            let south = southern
            let start = Calendar.current.startOfDay(for: date)
            let days = await Task.detached(priority: .utility) { () -> [CalendarDay] in
                var out: [CalendarDay] = []
                for i in 0..<30 {
                    guard let noon = Calendar.current.date(byAdding: .hour, value: 12 + 24 * i, to: start) else { continue }
                    let s = MoonMath.state(noon)
                    let img = MoonRenderer.phase(elongation: s.elongation, px: 110, sampler: smp, southern: south)
                    out.append(CalendarDay(id: i, date: noon, illumination: s.illumination, image: img))
                }
                return out
            }.value
            calendar = days
        }
    }

    private var dayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    /// Apre la Luna a tutto schermo: subito l'immagine già pronta, poi una versione a risoluzione maggiore.
    private func openZoom(_ st: MoonState) {
        zoomImage = image
        showZoom = true
        let smp = store.sampler
        let e = st.elongation
        let south = southern
        Task {
            let big = await Task.detached(priority: .userInitiated) {
                MoonRenderer.phase(elongation: e, px: 1600, sampler: smp, southern: south)
            }.value
            if let big, showZoom { zoomImage = big }
        }
    }

    private func renderKey(_ st: MoonState) -> String {
        "\(Int(st.elongation * 20))-\(southern)-\(store.loadedQuality?.rawValue ?? "p")"
    }

    // MARK: Schede

    private func moonCard(_ st: MoonState) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.black).frame(width: 300, height: 300)
                if let img = image {
                    Image(uiImage: img).resizable().scaledToFit().frame(width: 300, height: 300)
                } else {
                    ProgressView()
                }
            }
            .shadow(color: Color.white.opacity(0.10), radius: 24)
            .contentShape(Circle())
            .onLongPressGesture(minimumDuration: 1.0) {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                openZoom(st)
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Tenere premuto per ingrandire la Luna")
            .accessibilityAction(named: "Ingrandisci") { openZoom(st) }
            Text(st.name).font(.system(size: 28, weight: .semibold, design: .serif))
            Text("Illuminata al \(Int((st.illumination * 100).rounded()))%")
                .font(.subheadline)
                .foregroundStyle(Theme.brass)
            Text("Tenere premuto sulla Luna per ingrandirla")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card()
    }

    private func infoCard(_ st: MoonState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Età della Luna", value: "\(Geo.number(st.ageDays, 1)) giorni")
            LabeledContent("Distanza", value: "\(Geo.number(st.distanceKm, 0)) km")
            LabeledContent("Diametro apparente", value: "\(Geo.number(st.angularDiameter, 1))′")
            LabeledContent("Fase", value: st.waxing ? "Crescente" : "Calante")
            if let rs = riseSet {
                Divider().overlay(Color.white.opacity(0.1))
                if let r = rs.rise { LabeledContent("Sorge", value: r.formatted(date: .omitted, time: .shortened)) }
                if let t = rs.transit { LabeledContent("Culmina", value: t.formatted(date: .omitted, time: .shortened)) }
                if let s = rs.set { LabeledContent("Tramonta", value: s.formatted(date: .omitted, time: .shortened)) }
            }
            Toggle("Come si vede dall'emisfero sud", isOn: $southern)
                .tint(Theme.brass)
                .font(.subheadline)
        }
        .font(.subheadline)
        .card()
    }

    private var dateCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Ora reale", isOn: $live)
                .tint(Theme.brass)
                .onChange(of: live) { _, isLive in if isLive { date = Date() } }
            if !live {
                DatePicker("Data e ora", selection: $date)
                HStack {
                    Button("−1 giorno") { date = date.addingTimeInterval(-86400) }
                    Spacer()
                    Button("+1 giorno") { date = date.addingTimeInterval(86400) }
                    Spacer()
                    Button("+1 mese") { date = date.addingTimeInterval(86400 * 29.53) }
                }
                .font(.footnote)
            }
        }
        .card()
    }

    private var eventsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Prossime fasi").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(events) { e in
                HStack {
                    Text(e.name)
                    Spacer()
                    Text(e.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
                Divider().overlay(Color.white.opacity(0.08))
            }
        }
        .card()
    }

    private var calendarCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Prossimi 30 giorni").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 8) {
                ForEach(calendar) { day in
                    VStack(spacing: 2) {
                        ZStack {
                            Circle().fill(Color.black)
                            if let img = day.image {
                                Image(uiImage: img).resizable().scaledToFit()
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                        Text(day.date.formatted(.dateTime.day()))
                            .font(.caption2.weight(.semibold))
                        Text("\(Int((day.illumination * 100).rounded()))%")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .onTapGesture {
                        live = false
                        date = day.date
                    }
                }
            }
            Text("Tocca un giorno per vedere la Luna di quella data.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }
}

// MARK: - Mappa

struct MoonMapTab: View {
    @EnvironmentObject private var store: MoonTextureStore
    @Binding var focus: MoonFeature?
    @State private var style = 0                 // 0 piana, 1 globo
    @State private var showDownload = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Picker("Vista", selection: $style) {
                    Text("Mappa piana").tag(0)
                    Text("Globo").tag(1)
                }
                .pickerStyle(.segmented)
                Button { showDownload = true } label: {
                    Image(systemName: "arrow.down.circle").font(.title2)
                }
                .tint(Theme.brass)
            }
            .padding(.horizontal)

            if let m = store.message {
                Text(m).font(.caption).foregroundStyle(Theme.brass).padding(.horizontal)
            }
            if store.busy { ProgressView().tint(Theme.brass) }

            if style == 0 {
                FlatMoonMap(focus: $focus)
            } else {
                MoonGlobe()
            }
        }
        .sheet(isPresented: $showDownload) { MoonDownloadSheet().presentationDetents([.medium]) }
    }
}

struct MoonDownloadSheet: View {
    @EnvironmentObject private var store: MoonTextureStore
    @Environment(\.dismiss) private var dismiss
    @State private var tileBytes = MoonTileCache.shared.diskBytes()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("La mappa fotografica è quella della NASA (sonda Lunar Reconnaissance Orbiter, \"CGI Moon Kit\"), di pubblico dominio. Viene scaricata una volta sola e resta sul telefono.")
                        .font(.footnote)
                }
                Section("Qualità") {
                    ForEach(MoonTextureStore.Quality.allCases) { q in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(q.title)
                                Text(q.sizeText).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if store.loadedQuality == q {
                                Label("In uso", systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(Theme.brass)
                            } else {
                                Button(store.isDownloaded(q) ? "Usa" : "Scarica") {
                                    Task { await store.download(q) }
                                }
                                .buttonStyle(.bordered)
                                .disabled(store.busy)
                            }
                        }
                    }
                }
                Section("Dettaglio NASA (mappa piana)") {
                    Text("Le foto ad altissima definizione (mosaico LRO, circa 100 metri per pixel) si scaricano a tasselli, solo per la zona che si guarda, e restano salvate sul telefono.")
                        .font(.footnote)
                    HStack {
                        Text("Spazio occupato")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: Int64(tileBytes), countStyle: .file))
                            .foregroundStyle(.secondary)
                    }
                    if tileBytes > 0 {
                        Button("Elimina le zone salvate", role: .destructive) {
                            MoonTileCache.shared.clearDisk()
                            tileBytes = MoonTileCache.shared.diskBytes()
                        }
                    }
                }
                if store.busy {
                    Section { HStack { ProgressView(); Text(store.message ?? "Scarico…").font(.footnote) } }
                } else if let m = store.message {
                    Section { Text(m).font(.footnote) }
                }
                if store.isDownloaded(.hd4k) || store.isDownloaded(.hd8k) {
                    Section {
                        Button("Elimina le immagini ad alta definizione", role: .destructive) {
                            store.remove(.hd8k)
                            store.remove(.hd4k)
                        }
                    }
                }
            }
            .navigationTitle("Immagini della Luna")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } } }
        }
    }
}

// MARK: - Luoghi

struct MoonPlacesTab: View {
    var onShow: (MoonFeature) -> Void
    @State private var query = ""
    @State private var selected: MoonFeature?

    private func norm(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
    }

    private func items(_ kind: MoonFeature.Kind) -> [MoonFeature] {
        let q = norm(query).trimmingCharacters(in: .whitespaces)
        return MoonCatalog.all
            .filter { $0.kind == kind }
            .filter { q.isEmpty || norm($0.name).contains(q) || norm($0.italian).contains(q) }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    var body: some View {
        List {
            ForEach([MoonFeature.Kind.mare, .crater, .mountains, .landing], id: \.rawValue) { kind in
                let list = items(kind)
                if !list.isEmpty {
                    Section("\(kind.rawValue) (\(list.count))") {
                        ForEach(list) { f in
                            Button { selected = f } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.displayName).foregroundStyle(.primary)
                                    if !f.italian.isEmpty && f.italian != f.name {
                                        Text(f.name).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .listRowBackground(Color.white.opacity(0.05))
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $query, prompt: "Cerca un mare, un cratere, una missione")
        .sheet(item: $selected) { f in
            MoonFeatureSheet(feature: f) {
                selected = nil
                onShow(f)
            }
            .presentationDetents([.medium, .large])
        }
    }
}

struct MoonFeatureSheet: View {
    let feature: MoonFeature
    var onShowOnMap: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(feature.displayName).font(.system(size: 28, weight: .semibold, design: .serif))
                        if feature.displayName != feature.name {
                            Text(feature.name).font(.subheadline).foregroundStyle(Theme.brass)
                        }
                        Text(feature.kind.rawValue).font(.caption).foregroundStyle(.secondary)
                    }
                    .card()

                    VStack(alignment: .leading, spacing: 8) {
                        LabeledContent("Latitudine", value: "\(Geo.number(abs(feature.lat), 2))° \(feature.lat >= 0 ? "N" : "S")")
                        LabeledContent("Longitudine", value: "\(Geo.number(abs(feature.lon), 2))° \(feature.lon >= 0 ? "E" : "O")")
                        if feature.size > 0 {
                            LabeledContent(feature.kind == .mountains ? "Lunghezza" : "Diametro", value: "\(Geo.number(feature.size, feature.size < 10 ? 1 : 0)) km")
                        }
                    }
                    .font(.subheadline)
                    .card()

                    if !feature.note.isEmpty {
                        Text(feature.note).font(.body).card()
                    }

                    Button {
                        dismiss()
                        onShowOnMap()
                    } label: {
                        Label("Mostra sulla mappa", systemImage: "map").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(Theme.brass)
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } } }
        }
    }
}
