import SwiftUI
import SwiftData
import CoreLocation

struct PositionSnapshot: Identifiable {
    let id = UUID()
    let latitude: Double
    let longitude: Double
    let altitude: Double
}

struct HomeView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var whereAmI: PlaceService
    @Environment(\.modelContext) private var context
    @AppStorage("compassStyle") private var styleRaw = CompassStyle.classic.rawValue
    @AppStorage("coordFormat") private var coordFormat = 0
    @State private var showCoordFormats = false
    @State private var showFind = false
    @State private var showStylePicker = false
    @AppStorage("altimeterStyle") private var altStyleRaw = AltimeterStyle.classic.rawValue
    @State private var showAltPicker = false
    @State private var showFullCompass = false
    @State private var showSettings = false
    @State private var showFullAltimeter = false
    @State private var snapshot: PositionSnapshot?
    @State private var toast: String?

    private var style: CompassStyle { CompassStyle(rawValue: styleRaw) ?? .classic }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    permissionBanner
                    placeCard
                    instrumentsRow
                    coordinatesCard
                    shortcuts
                    actions
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("GeoTrek")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Impostazioni")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showStylePicker) {
                CompassPickerSheet(styleRaw: $styleRaw)
            }
            .sheet(isPresented: $showFind) {
                NavigationStack {
                    FindHubView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Fine") { showFind = false }
                            }
                        }
                }
            }
            .sheet(isPresented: $showCoordFormats) {
                NavigationStack {
                    CoordinateFormatsView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Fine") { showCoordFormats = false }
                            }
                        }
                }
            }
            .fullScreenCover(isPresented: $showFullCompass) {
                FullCompassView(styleRaw: $styleRaw)
            }
            .fullScreenCover(isPresented: $showFullAltimeter) {
                FullAltimeterView(styleRaw: $altStyleRaw)
            }
            .sheet(isPresented: $showAltPicker) {
                AltimeterPickerSheet(styleRaw: $altStyleRaw, altitude: sensors.bestAltitude ?? 0)
            }
            .sheet(item: $snapshot) { snap in
                SavePlaceSheet(snapshot: snap)
                    .presentationDetents([.medium, .large])
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThickMaterial, in: Capsule())
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    // MARK: Permessi

    @ViewBuilder
    private var permissionBanner: some View {
        if sensors.authStatus == .denied || sensors.authStatus == .restricted {
            VStack(alignment: .leading, spacing: 8) {
                Text("Posizione non autorizzata").font(.headline)
                Text("Per mostrare coordinate, altitudine e bussola, GeoTrek deve poter usare la posizione. Attivala nelle Impostazioni.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Apri Impostazioni") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.brass)
            }
            .card()
        }
    }

    // MARK: Luogo

    private var placeCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Dove sei?").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brass)
            if let p = whereAmI.info {
                Text(p.locality ?? p.subLocality ?? p.nearby ?? "Località senza nome")
                    .font(.system(size: 28, weight: .semibold, design: .serif))
                if let sub = p.subLocality, sub != p.locality {
                    Text(sub).font(.subheadline)
                }
                if let near = p.nearby, near != p.locality {
                    Text("Zona: \(near)").font(.subheadline)
                }
                if let prov = p.province, prov != p.locality {
                    Text("Provincia di \(prov)").font(.footnote).foregroundStyle(.secondary)
                }
                let line = [p.region, p.country].compactMap { $0 }.joined(separator: ", ")
                if !line.isEmpty {
                    Text(line).font(.footnote).foregroundStyle(.secondary)
                }
                let detail = [p.street, p.postalCode.map { "CAP \($0)" }].compactMap { $0 }.joined(separator: ", ")
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                if whereAmI.isStale {
                    Label("Ultimo luogo noto: in attesa di aggiornare", systemImage: "wifi.slash")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else if whereAmI.failed {
                Text("Non riesco a ricavare il nome del luogo. Serve la connessione a Internet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("Cerco il luogo…").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .tintedCard(Theme.teal, strength: 0.30)
    }

    // MARK: Bussola e altimetro (affiancati)

    private var instrumentsRow: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 12) {
                compassCard
                altimeterCard
            }
            .fixedSize(horizontal: false, vertical: true)
            Text("Tocca per ingrandire · tieni premuto per cambiare modello")
                .font(.caption2)
                .foregroundStyle(.secondary)
            altimeterControls
        }
    }

    private var compassCard: some View {
        VStack(spacing: 8) {
            CompassView(style: style, heading: sensors.headingUnwrapped)
                .aspectRatio(1, contentMode: .fit)
            Text("Direzione").font(.caption2).foregroundStyle(.secondary)
            Text("\(Int(sensors.heading.rounded()) % 360)° \(Geo.cardinal(sensors.heading))")
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(sensors.hasHeading
                 ? (sensors.useTrueNorth ? "Nord geografico" : "Nord magnetico")
                 : "Bussola non disponibile (nel simulatore manca il magnetometro)")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bussola")
        .accessibilityValue(sensors.hasHeading
            ? "\(Int(sensors.heading.rounded()) % 360) gradi, \(Geo.cardinal(sensors.heading)), \(sensors.useTrueNorth ? "nord geografico" : "nord magnetico")"
            : "non disponibile")
        .accessibilityHint("Tocca due volte per ingrandire")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { showFullCompass = true }
        .accessibilityAction(named: "Cambia modello") { showStylePicker = true }
        .onTapGesture { showFullCompass = true }
        .onLongPressGesture(minimumDuration: 0.5) {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showStylePicker = true
        }
    }

    private var altimeterCard: some View {
        let alt = sensors.bestAltitude
        return VStack(spacing: 8) {
            AltimeterView(style: AltimeterStyle(rawValue: altStyleRaw) ?? .classic, altitude: alt ?? 0)
                .aspectRatio(1, contentMode: .fit)
            Text("Altitudine").font(.caption2).foregroundStyle(.secondary)
            Text("\(alt.map { Geo.number($0) } ?? "–") m")
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(sensors.altitudeSource)
                .font(.caption2)
                .foregroundStyle(Theme.brass)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Altimetro")
        .accessibilityValue(alt.map { "\(Geo.number($0)) metri. \(sensors.altitudeSource)" } ?? "quota non disponibile")
        .accessibilityHint("Tocca due volte per ingrandire")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { showFullAltimeter = true }
        .accessibilityAction(named: "Cambia modello") { showAltPicker = true }
        .onTapGesture { showFullAltimeter = true }
        .onLongPressGesture(minimumDuration: 0.5) {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showAltPicker = true
        }
    }

    /// Scelta della fonte di quota e dati di dettaglio.
    private var altimeterControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Misura la quota con", selection: $sensors.preferredAltitude) {
                Text("Barometro").tag(0)
                Text("GPS").tag(1)
            }
            .pickerStyle(.segmented)
            HStack(alignment: .top) {
                if let l = sensors.location, l.verticalAccuracy > 0 {
                    stat("GPS", "\(Geo.number(l.altitude)) m (±\(Geo.number(l.verticalAccuracy)))")
                }
                if let p = sensors.pressure {
                    stat("Pressione", "\(Geo.number(p, 1)) hPa")
                }
                Spacer()
                if sensors.baroOffset != nil {
                    Button("Ricalibra col GPS") { sensors.recalibrate() }
                        .font(.caption)
                }
            }
        }
        .card()
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.footnote.monospacedDigit())
        }
    }

    // MARK: Coordinate

    private var coordinatesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Coordinate").font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Picker("Formato", selection: $coordFormat) {
                    Text("Decimali").tag(0)
                    Text("Gradi").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }
            if let l = sensors.location {
                Text(Geo.latString(l.coordinate.latitude, format: coordFormat))
                    .font(.system(.title3, design: .monospaced, weight: .medium))
                Text(Geo.lonString(l.coordinate.longitude, format: coordFormat))
                    .font(.system(.title3, design: .monospaced, weight: .medium))
                HStack {
                    Text("Precisione ±\(Geo.number(l.horizontalAccuracy)) m")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        showCoordFormats = true
                    } label: {
                        Label("Altri formati", systemImage: "square.grid.2x2")
                    }
                    .font(.caption)
                    Button {
                        UIPasteboard.general.string = Geo.plain(l.coordinate.latitude, l.coordinate.longitude)
                        showToast("Coordinate copiate")
                    } label: {
                        Label("Copia", systemImage: "doc.on.doc")
                    }
                    .font(.caption)
                }
            } else {
                Text("In attesa del segnale GPS…").foregroundStyle(.secondary)
            }
        }
        .tintedCard(Theme.teal, strength: 0.20)
    }

    // MARK: Scorciatoie

    private func shortcutLabel(_ title: String, _ symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Theme.brass).accessibilityHidden(true)
            Text(title).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var shortcuts: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Scorciatoie").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
            HStack(spacing: 10) {
                NavigationLink { BarometerView() } label: {
                    shortcutLabel("Barometro", "gauge.with.dots.needle.bottom.50percent")
                }
                NavigationLink { MoonHubView() } label: {
                    shortcutLabel("Luna", "moonphase.waxing.gibbous")
                }
                NavigationLink { SunView() } label: {
                    shortcutLabel("Sole", "sunrise.fill")
                }
                Button { showFind = true } label: {
                    shortcutLabel("Ritrova", "location.north.circle.fill")
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Azioni

    private var actions: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button { prepareSave() } label: {
                    Label("Salva posizione", systemImage: "mappin.and.ellipse").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button { recordEntry() } label: {
                    Label("Registra", systemImage: "clock.arrow.circlepath").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            Button { showFind = true } label: {
                Label("Ritrova una posizione", systemImage: "location.north.circle.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .controlSize(.large)
        .tint(Theme.brass)
    }

    private func prepareSave() {
        guard let l = sensors.location else {
            showToast("Posizione non ancora disponibile")
            return
        }
        snapshot = PositionSnapshot(latitude: l.coordinate.latitude,
                                    longitude: l.coordinate.longitude,
                                    altitude: sensors.bestAltitude ?? l.altitude)
    }

    private func recordEntry() {
        guard let l = sensors.location else {
            showToast("Posizione non ancora disponibile")
            return
        }
        let entry = LogEntry(latitude: l.coordinate.latitude,
                             longitude: l.coordinate.longitude,
                             altitude: sensors.bestAltitude ?? l.altitude,
                             pressure: sensors.pressure,
                             heading: sensors.hasHeading ? sensors.heading : nil)
        context.insert(entry)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showToast("Rilevazione registrata")
    }

    private func showToast(_ text: String) {
        withAnimation { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation { toast = nil }
        }
    }
}

// MARK: - Scelta del modello di bussola

struct CompassPickerSheet: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.dismiss) private var dismiss
    @Binding var styleRaw: String

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(CompassStyle.allCases) { st in
                        Button {
                            styleRaw = st.rawValue
                            UISelectionFeedbackGenerator().selectionChanged()
                            dismiss()
                        } label: {
                            VStack(spacing: 8) {
                                CompassView(style: st, heading: sensors.headingUnwrapped)
                                    .overlay(
                                        Circle()
                                            .stroke(Theme.brass, lineWidth: styleRaw == st.rawValue ? 3 : 0)
                                            .padding(-5)
                                    )
                                Text(st.title).font(.headline)
                                Text(st.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()

                Toggle("Nord geografico (invece del magnetico)", isOn: $sensors.useTrueNorth)
                    .padding()
                    .card()
                    .padding(.horizontal)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Modello di bussola")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Salvataggio di un punto

struct SavePlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let snapshot: PositionSnapshot
    @State private var name = ""
    @State private var note = ""
    @Query(sort: \SavedPlace.date, order: .reverse) private var places: [SavedPlace]
    @EnvironmentObject private var sensors: SensorManager

    /// Fino a cinque punti già salvati, dal più vicino.
    private var nearby: [SavedPlace] {
        guard let l = sensors.location else { return Array(places.prefix(5)) }
        let sorted = places.sorted {
            l.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))
                < l.distance(from: CLLocation(latitude: $1.latitude, longitude: $1.longitude))
        }
        return Array(sorted.prefix(5))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nome del punto", text: $name)
                    TextField("Nota (facoltativa)", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                }
                Section("Posizione") {
                    LabeledContent("Latitudine", value: Geo.latString(snapshot.latitude, format: 0))
                    LabeledContent("Longitudine", value: Geo.lonString(snapshot.longitude, format: 0))
                    LabeledContent("Altitudine", value: "\(Geo.number(snapshot.altitude)) m")
                }
                if !places.isEmpty {
                    Section("Punti già salvati") {
                        ForEach(nearby) { place in
                            NavigationLink {
                                PlaceDetailView(place: place)
                            } label: {
                                PlaceRow(place: place)
                            }
                        }
                        NavigationLink {
                            FindPlacesView()
                        } label: {
                            Label("Vedi tutti e ritrova", systemImage: "list.bullet")
                        }
                    }
                }
            }
            .navigationTitle("Salva posizione")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { save() }
                }
            }
        }
        .onAppear {
            if name.isEmpty {
                name = "Punto del " + Date.now.formatted(date: .abbreviated, time: .shortened)
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = SavedPlace(name: trimmed.isEmpty ? "Punto senza nome" : trimmed,
                               note: note,
                               latitude: snapshot.latitude,
                               longitude: snapshot.longitude,
                               altitude: snapshot.altitude)
        context.insert(place)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}
