import SwiftUI
import Charts

enum PressureUnit: Int, CaseIterable, Identifiable {
    case hpa, mmhg, inhg, kpa, atm, psi, bar

    var id: Int { rawValue }

    var symbol: String {
        switch self {
        case .hpa: return "hPa"
        case .mmhg: return "mmHg"
        case .inhg: return "inHg"
        case .kpa: return "kPa"
        case .atm: return "atm"
        case .psi: return "psi"
        case .bar: return "bar"
        }
    }

    /// Fattore di conversione da hPa.
    var perHPa: Double {
        switch self {
        case .hpa: return 1
        case .mmhg: return 0.750061683
        case .inhg: return 0.0295299830714
        case .kpa: return 0.1
        case .atm: return 0.000986923267
        case .psi: return 0.0145037738
        case .bar: return 0.001
        }
    }

    var decimals: Int {
        switch self {
        case .hpa, .mmhg: return 1
        case .inhg, .kpa: return 2
        case .psi: return 2
        case .atm, .bar: return 3
        }
    }

    func text(_ hPa: Double) -> String { Geo.number(hPa * perHPa, decimals) }
}

enum BarometerModel: Int, CaseIterable, Identifiable {
    case aneroid, digital, arc, marine, mercury, strip

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .aneroid: return "Aneroide"
        case .digital: return "Digitale"
        case .arc: return "Ad anello"
        case .marine: return "Marino"
        case .mercury: return "A mercurio"
        case .strip: return "A striscia"
        }
    }

    var subtitle: String {
        switch self {
        case .aneroid: return "Quadrante d'epoca in ottone"
        case .digital: return "Cifre a cristalli liquidi"
        case .arc: return "Indicatore ad arco colorato"
        case .marine: return "Quadrante blu notte da nave"
        case .mercury: return "Colonna di mercurio su tavola di legno"
        case .strip: return "Barra a zone: pioggia, variabile, bello"
        }
    }
}

struct BarometerView: View {
    @EnvironmentObject private var sensors: SensorManager
    @EnvironmentObject private var weather: WeatherService
    @AppStorage("baroSource") private var sourceRaw = 0      // 0 = sensore, 1 = internet
    @AppStorage("baroModel") private var modelRaw = 0
    @AppStorage("baroSeaLevel") private var reduceToSea = true
    @AppStorage("pressureUnit") private var unitRaw = 0
    @State private var showModelPicker = false
    @State private var showFull = false

    private var unit: PressureUnit { PressureUnit(rawValue: unitRaw) ?? .hpa }

    private var model: BarometerModel { BarometerModel(rawValue: modelRaw) ?? .aneroid }
    private var online: Bool { sourceRaw == 1 }

    private var pressure: Double? {
        if online { return reduceToSea ? weather.pressureMSL : weather.surfacePressure }
        return reduceToSea ? sensors.seaLevelPressure : sensors.pressure
    }

    private var samples: [PressureSample] { online ? weather.history : sensors.pressureHistory }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                controls
                display
                    .card()
                details
                if samples.count > 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Andamento (hPa, livello del mare)").font(.footnote).foregroundStyle(.secondary)
                        Chart(samples) { s in
                            LineMark(x: .value("Ora", s.date), y: .value("hPa", s.value))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Theme.brass)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 140)
                    }
                    .card()
                }
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Barometro")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showFull) {
            FullBarometerView(modelRaw: $modelRaw, pressure: pressure, unit: unit, outlookText: pressure.map { outlook($0) })
        }
        .sheet(isPresented: $showModelPicker) {
            BarometerPickerSheet(modelRaw: $modelRaw, pressure: pressure, unit: unit)
        }
        .onAppear { weather.refresh(for: sensors.location) }
        .onChange(of: sourceRaw) { _, _ in
            if sourceRaw == 1 { weather.refresh(for: sensors.location) }
        }
        .onChange(of: sensors.location != nil) { _, hasLocation in
            if hasLocation && online { weather.refresh(for: sensors.location) }
        }
    }

    // MARK: Comandi

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Origine", selection: $sourceRaw) {
                Text("Sensore del telefono").tag(0)
                Text("Internet").tag(1)
            }
            .pickerStyle(.segmented)

            Button {
                showModelPicker = true
            } label: {
                HStack {
                    Label("Modello", systemImage: "gauge.with.dots.needle.bottom.50percent")
                    Spacer()
                    Text(model.title).foregroundStyle(Theme.brass)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }
                .font(.subheadline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack {
                Text("Unità di misura").font(.subheadline)
                Spacer()
                Picker("Unità di misura", selection: $unitRaw) {
                    ForEach(PressureUnit.allCases) { u in Text(u.symbol).tag(u.rawValue) }
                }
                .pickerStyle(.menu)
                .tint(Theme.brass)
            }

            Toggle("Riduci al livello del mare", isOn: $reduceToSea)
                .font(.subheadline)
                .tint(Theme.brass)
        }
    }

    // MARK: Strumento

    @ViewBuilder
    private var display: some View {
        VStack(spacing: 10) {
            BarometerFace(model: model, pressure: pressure, unit: unit)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Barometro")
                .accessibilityValue(pressure.map { "\(unit.text($0)) \(unit.symbol)" } ?? "pressione non disponibile")
                .accessibilityHint("Tocca due volte per ingrandire")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { showFull = true }
                .accessibilityAction(named: "Cambia modello") { showModelPicker = true }
                .onTapGesture { showFull = true }
                .onLongPressGesture(minimumDuration: 0.5) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    showModelPicker = true
                }
            if model != .digital, let p = pressure {
                Text("\(unit.text(p)) \(unit.symbol)")
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            Text("Tocca per ingrandire · tieni premuto per cambiare modello")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Dettagli e stato

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let p = pressure {
                Text(outlook(p)).font(.headline)
            }
            if let t = pressureTrend(samples) {
                Label("\(t.label) (\(t.delta3h >= 0 ? "+" : "")\(Geo.number(t.delta3h * unit.perHPa, unit.decimals)) \(unit.symbol) in 3 ore)", systemImage: t.symbol)
                    .font(.subheadline)
                    .foregroundStyle(Theme.brass)
            } else {
                Text(online ? "Tendenza non disponibile." : "La tendenza compare dopo circa un'ora di rilevazioni con l'app aperta.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider().overlay(Color.white.opacity(0.1))

            if online {
                if weather.isLoading {
                    HStack { ProgressView(); Text("Scarico i dati…").font(.footnote) }
                } else if weather.failed {
                    Text("Non riesco a scaricare i dati: controlla la connessione.")
                        .font(.footnote)
                        .foregroundStyle(Theme.signal)
                } else if let u = weather.updated {
                    Text("Dati di Open-Meteo per la tua zona, aggiornati alle \(u.formatted(date: .omitted, time: .shortened)).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button("Aggiorna ora") { weather.refresh(for: sensors.location, force: true) }
                    .font(.footnote)
            } else if !sensors.baroAvailable {
                Text("Questo dispositivo non ha il barometro: usa i dati da Internet.")
                    .font(.footnote)
                    .foregroundStyle(Theme.signal)
            } else {
                if let raw = sensors.pressure {
                    Text("Alla quota attuale: \(unit.text(raw)) \(unit.symbol)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Text("Il sensore misura la pressione dove ti trovi. Con \"Riduci al livello del mare\" il valore diventa confrontabile con i bollettini.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func outlook(_ p: Double) -> String {
        if p < 1000 { return "Bassa pressione: tempo instabile" }
        if p < 1020 { return "Pressione nella norma" }
        return "Alta pressione: tempo stabile"
    }
}

// MARK: - Barometro aneroide

struct AneroidDial: View {
    let pressure: Double?
    var theme: AneroidTheme = .classic

    private func angle(_ p: Double) -> Double {
        -135 + (min(max(p, 950), 1050) - 950) / 100 * 270
    }

    private var numbers: [DialLabel] {
        [960, 980, 1000, 1020, 1040].map { DialLabel(text: "\($0)", angle: angle(Double($0)), color: theme.ink) }
    }

    private var words: [DialLabel] {
        theme.words.map { DialLabel(text: $0.text, angle: angle($0.pressure), color: theme.ink.opacity(0.8)) }
    }

    var body: some View {
        SquareReader { s in
            let r = s / 2
            ZStack {
                MetalBezel(light: theme.bezelLight, dark: theme.bezelDark)
                Circle()
                    .fill(RadialGradient(colors: [theme.faceLight, theme.faceDark],
                                         center: .center, startRadius: 0, endRadius: r))
                    .padding(r * 0.07)
                ArcTicks(startAngle: -135, endAngle: 135, count: 100, length: 0.03).stroke(theme.ink.opacity(0.6), lineWidth: 0.8).padding(r * 0.13)
                ArcTicks(startAngle: -135, endAngle: 135, count: 10, length: 0.07).stroke(theme.ink, lineWidth: 2).padding(r * 0.13)
                DialLabelsView(labels: numbers, radiusFraction: 0.72, fontScale: 0.12, design: .serif, upright: true)
                DialLabelsView(labels: words, radiusFraction: 0.40, fontScale: 0.11, design: .serif, weight: .regular, upright: true)
                Text("hPa")
                    .font(.system(size: r * 0.11, weight: .medium, design: .serif))
                    .foregroundStyle(theme.ink)
                    .offset(y: r * 0.62)
                if let p = pressure {
                    HandShape(length: 0.66, width: 0.04, tail: 0.15)
                        .fill(theme.hand)
                        .rotationEffect(.degrees(angle(p)))
                        .animation(.easeOut(duration: 0.5), value: p)
                }
                CenterCap(size: r * 0.1)
                GlassShine().padding(r * 0.07)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}
