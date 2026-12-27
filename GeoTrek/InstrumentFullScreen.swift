import SwiftUI

// MARK: - Strumenti a tutto schermo
// Un tocco su bussola, altimetro o barometro li apre qui, in versione ingrandita.
// Tenendo premuto lo strumento (o col pulsante "Modello") si sceglie il modello.

/// Pulsanti comuni in barra: chiudi e scelta del modello.
private struct FullInstrumentToolbar: ToolbarContent {
    let close: () -> Void
    let pickModel: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Chiudi", action: close)
        }
        ToolbarItem(placement: .primaryAction) {
            Button(action: pickModel) {
                Label("Modello", systemImage: "slider.horizontal.3")
            }
        }
    }
}

// MARK: Bussola

struct FullCompassView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.dismiss) private var dismiss
    @Binding var styleRaw: String
    @State private var showPicker = false

    private var style: CompassStyle { CompassStyle(rawValue: styleRaw) ?? .classic }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 0)
                CompassView(style: style, heading: sensors.headingUnwrapped)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Bussola")
                    .accessibilityValue("\(Int(sensors.heading.rounded()) % 360) gradi, \(Geo.cardinal(sensors.heading))")
                    .accessibilityAction(named: "Cambia modello") { showPicker = true }
                    .onLongPressGesture(minimumDuration: 0.5) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        showPicker = true
                    }
                VStack(spacing: 6) {
                    Text("\(Int(sensors.heading.rounded()) % 360)° \(Geo.cardinal(sensors.heading))")
                        .font(.system(size: 44, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Label(sensors.useTrueNorth ? "Nord geografico" : "Nord magnetico", systemImage: "location.north.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text("Tieni premuto lo strumento per cambiare modello")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Bussola")
            .navigationBarTitleDisplayMode(.inline)
            .keepScreenAwake()
            .toolbar { FullInstrumentToolbar(close: { dismiss() }, pickModel: { showPicker = true }) }
            .sheet(isPresented: $showPicker) {
                CompassPickerSheet(styleRaw: $styleRaw)
            }
        }
    }
}

// MARK: Altimetro

struct FullAltimeterView: View {
    @EnvironmentObject private var sensors: SensorManager
    @Environment(\.dismiss) private var dismiss
    @Binding var styleRaw: String
    @State private var showPicker = false

    private var style: AltimeterStyle { AltimeterStyle(rawValue: styleRaw) ?? .classic }

    var body: some View {
        let alt = sensors.bestAltitude
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 0)
                AltimeterView(style: style, altitude: alt ?? 0)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Altimetro")
                    .accessibilityValue(alt.map { "\(Geo.number($0)) metri" } ?? "quota non disponibile")
                    .accessibilityAction(named: "Cambia modello") { showPicker = true }
                    .onLongPressGesture(minimumDuration: 0.5) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        showPicker = true
                    }
                VStack(spacing: 6) {
                    Text("\(alt.map { Geo.number($0) } ?? "–") m")
                        .font(.system(size: 48, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(sensors.altitudeSource)
                        .font(.subheadline)
                        .foregroundStyle(Theme.brass)
                    HStack(spacing: 20) {
                        if let l = sensors.location, l.verticalAccuracy > 0 {
                            Text("GPS \(Geo.number(l.altitude)) m (±\(Geo.number(l.verticalAccuracy)))")
                        }
                        if let p = sensors.pressure {
                            Text("\(Geo.number(p, 1)) hPa")
                        }
                    }
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text("Tieni premuto lo strumento per cambiare modello")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Altimetro")
            .navigationBarTitleDisplayMode(.inline)
            .keepScreenAwake()
            .toolbar { FullInstrumentToolbar(close: { dismiss() }, pickModel: { showPicker = true }) }
            .sheet(isPresented: $showPicker) {
                AltimeterPickerSheet(styleRaw: $styleRaw, altitude: alt ?? 0)
            }
        }
    }
}

// MARK: Barometro

struct FullBarometerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var modelRaw: Int
    let pressure: Double?
    let unit: PressureUnit
    let outlookText: String?
    @State private var showPicker = false

    private var model: BarometerModel { BarometerModel(rawValue: modelRaw) ?? .aneroid }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 0)
                BarometerFace(model: model, pressure: pressure, unit: unit, enlarged: true)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Barometro")
                    .accessibilityValue(pressure.map { "\(unit.text($0)) \(unit.symbol)" } ?? "pressione non disponibile")
                    .accessibilityAction(named: "Cambia modello") { showPicker = true }
                    .onLongPressGesture(minimumDuration: 0.5) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        showPicker = true
                    }
                if model != .digital, let p = pressure {
                    Text("\(unit.text(p)) \(unit.symbol)")
                        .font(.system(size: 44, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
                if let outlookText {
                    Text(outlookText).font(.headline).foregroundStyle(Theme.brass)
                }
                Spacer(minLength: 0)
                Text("Tieni premuto lo strumento per cambiare modello")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Barometro")
            .navigationBarTitleDisplayMode(.inline)
            .keepScreenAwake()
            .toolbar { FullInstrumentToolbar(close: { dismiss() }, pickModel: { showPicker = true }) }
            .sheet(isPresented: $showPicker) {
                BarometerPickerSheet(modelRaw: $modelRaw, pressure: pressure, unit: unit)
            }
        }
    }
}
