import SwiftUI

enum SpeedModel: Int, CaseIterable, Identifiable {
    case analog, digital, arc

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .analog: return "Analogico"
        case .digital: return "Digitale"
        case .arc: return "Ad anello"
        }
    }
}

enum SpeedUnit: Int, CaseIterable, Identifiable {
    case kmh, mph, ms, knots

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .kmh: return "km/h"
        case .mph: return "mph"
        case .ms: return "m/s"
        case .knots: return "nodi"
        }
    }

    /// Fattore di conversione da m/s.
    var factor: Double {
        switch self {
        case .kmh: return 3.6
        case .mph: return 2.2369363
        case .ms: return 1
        case .knots: return 1.9438445
        }
    }

    /// Fondoscala disponibili (divisibili per 10 per avere numeri tondi sul quadrante).
    var scales: [Double] {
        switch self {
        case .kmh: return [20, 50, 100, 200]
        case .mph: return [10, 30, 60, 120]
        case .ms: return [10, 20, 40, 80]
        case .knots: return [10, 30, 60, 100]
        }
    }
}

struct SpeedometerView: View {
    @EnvironmentObject private var sensors: SensorManager
    @AppStorage("speedModel") private var modelRaw = 0
    @AppStorage("speedUnit") private var unitRaw = 0
    @AppStorage("speedScale") private var scaleSel = 0      // 0 = automatica
    @State private var maxSpeed = 0.0
    @State private var movingSum = 0.0
    @State private var movingCount = 0

    private var model: SpeedModel { SpeedModel(rawValue: modelRaw) ?? .analog }
    private var unit: SpeedUnit { SpeedUnit(rawValue: unitRaw) ?? .kmh }
    private var value: Double { sensors.speed * unit.factor }

    private var scaleIndex: Int {
        if scaleSel > 0 { return min(scaleSel - 1, 3) }
        return unit.scales.firstIndex(where: { value <= $0 * 0.95 }) ?? 3
    }

    private var scaleMax: Double { unit.scales[scaleIndex] }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                controls
                display.card()
                stats
            }
            .padding()
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Tachimetro")
        .keepScreenAwake()
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sensors.speed) { _, new in
            maxSpeed = max(maxSpeed, new)
            if new > 0.5 {
                movingSum += new
                movingCount += 1
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Modello", selection: $modelRaw) {
                ForEach(SpeedModel.allCases) { m in Text(m.title).tag(m.rawValue) }
            }
            .pickerStyle(.segmented)

            Picker("Unità", selection: $unitRaw) {
                ForEach(SpeedUnit.allCases) { u in Text(u.label).tag(u.rawValue) }
            }
            .pickerStyle(.segmented)

            if model != .digital {
                Picker("Fondoscala", selection: $scaleSel) {
                    Text("Auto").tag(0)
                    ForEach(0..<4, id: \.self) { i in
                        Text(Geo.number(unit.scales[i])).tag(i + 1)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    @ViewBuilder
    private var display: some View {
        VStack(spacing: 8) {
            switch model {
            case .analog:
                SpeedDial(value: value, scaleMax: scaleMax, unit: unit.label)
                    .frame(maxWidth: 320)
            case .digital:
                LCDReadout(text: Geo.number(value, value < 10 ? 1 : 0), unit: unit.label, size: 72)
            case .arc:
                ArcGauge(fraction: value / scaleMax,
                         valueText: Geo.number(value, value < 10 ? 1 : 0),
                         unit: unit.label,
                         colors: [Color(red: 0.4, green: 0.85, blue: 0.6), Theme.brass, Theme.signal])
                    .frame(maxWidth: 300)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var stats: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                statBox("Massima", "\(Geo.number(maxSpeed * unit.factor, 1)) \(unit.label)")
                Spacer()
                statBox("Media in movimento", movingCount > 0 ? "\(Geo.number(movingSum / Double(movingCount) * unit.factor, 1)) \(unit.label)" : "–")
            }
            Button("Azzera massima e media") {
                maxSpeed = 0
                movingSum = 0
                movingCount = 0
            }
            .font(.footnote)
            Text("La velocità arriva dal GPS: è precisa all'aperto e in movimento, mentre da fermo può oscillare.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func statBox(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit())
        }
    }
}

struct SpeedDial: View {
    let value: Double
    let scaleMax: Double
    let unit: String

    private func angle(_ v: Double) -> Double {
        -135 + min(max(v / scaleMax, 0), 1) * 270
    }

    private var labels: [DialLabel] {
        (0...10).map { i in
            let v = scaleMax / 10 * Double(i)
            return DialLabel(text: Geo.number(v), angle: angle(v), color: i >= 9 ? Theme.signal : .white)
        }
    }

    var body: some View {
        SquareReader { s in
            let r = s / 2
            ZStack {
                MetalBezel(light: Color(white: 0.95), dark: Color(white: 0.38))
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.16), Color(white: 0.02)], center: .center, startRadius: 0, endRadius: r))
                    .padding(r * 0.07)
                ArcTicks(startAngle: -135, endAngle: 135, count: 50, length: 0.035).stroke(Color.white.opacity(0.5), lineWidth: 1).padding(r * 0.12)
                ArcTicks(startAngle: -135, endAngle: 135, count: 10, length: 0.08).stroke(Color.white, lineWidth: 2.6).padding(r * 0.12)
                ArcTicks(startAngle: 81, endAngle: 135, count: 10, length: 0.035).stroke(Theme.signal, lineWidth: 1.4).padding(r * 0.12)
                DialLabelsView(labels: labels, radiusFraction: 0.70, fontScale: 0.12, design: .default, weight: .medium, upright: true)

                VStack(spacing: 0) {
                    Text(Geo.number(value, value < 10 ? 1 : 0))
                        .font(.system(size: r * 0.3, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(unit)
                        .font(.system(size: r * 0.12, weight: .medium))
                        .foregroundStyle(Theme.brass)
                }
                .offset(y: r * 0.42)

                HandShape(length: 0.78, width: 0.04, tail: 0.18)
                    .fill(Theme.signal)
                    .rotationEffect(.degrees(angle(value)))
                    .animation(.easeOut(duration: 0.4), value: value)
                CenterCap(size: r * 0.13)
                GlassShine().padding(r * 0.07)
            }
            .shadow(color: .black.opacity(0.45), radius: r * 0.08, y: r * 0.04)
        }
    }
}
