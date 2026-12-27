import SwiftUI

// MARK: - Quadrante in due stili (classico e marino)

struct AneroidTheme {
    var ink: Color
    var faceLight: Color
    var faceDark: Color
    var bezelLight: Color
    var bezelDark: Color
    var hand: Color
    var words: [AneroidWord]

    static let classic = AneroidTheme(
        ink: Color(red: 0.24, green: 0.15, blue: 0.08),
        faceLight: Color(red: 0.98, green: 0.94, blue: 0.84),
        faceDark: Color(red: 0.80, green: 0.72, blue: 0.54),
        bezelLight: Color(red: 0.96, green: 0.82, blue: 0.48),
        bezelDark: Color(red: 0.42, green: 0.30, blue: 0.09),
        hand: Color(red: 0.24, green: 0.15, blue: 0.08),
        words: [AneroidWord(text: "Pioggia", pressure: 972), AneroidWord(text: "Variabile", pressure: 1000), AneroidWord(text: "Bello", pressure: 1028)]
    )

    static let marine = AneroidTheme(
        ink: Color.white,
        faceLight: Color(red: 0.12, green: 0.20, blue: 0.34),
        faceDark: Color(red: 0.03, green: 0.06, blue: 0.14),
        bezelLight: Color(red: 0.92, green: 0.94, blue: 0.97),
        bezelDark: Color(red: 0.32, green: 0.35, blue: 0.40),
        hand: Color(red: 1.0, green: 0.55, blue: 0.15),
        words: [AneroidWord(text: "Tempesta", pressure: 968), AneroidWord(text: "Variabile", pressure: 1000), AneroidWord(text: "Sereno", pressure: 1032)]
    )
}

struct AneroidWord {
    let text: String
    let pressure: Double
}

// MARK: - Colonna di mercurio

struct MercuryColumn: View {
    let pressure: Double?
    private let low = 950.0
    private let high = 1050.0

    private func fraction(_ p: Double) -> CGFloat {
        CGFloat((min(max(p, low), high) - low) / (high - low))
    }

    private var marks: [Int] { [950, 960, 970, 980, 990, 1000, 1010, 1020, 1030, 1040, 1050] }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let top: CGFloat = 22
            let tube = height - 44
            let level = pressure.map { fraction($0) } ?? 0
            ZStack {
                board
                tubeShape(centerX: width * 0.5, top: top, height: tube)
                mercury(centerX: width * 0.5, top: top, height: tube, level: level)
                ForEach(marks, id: \.self) { p in
                    markView(p, width: width, top: top, height: tube)
                }
                wordsView(width: width, top: top, height: tube)
            }
        }
        .frame(width: 230, height: 320)
    }

    private var board: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(LinearGradient(colors: [Color(red: 0.45, green: 0.29, blue: 0.14), Color(red: 0.28, green: 0.17, blue: 0.08)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    private func tubeShape(centerX: CGFloat, top: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(Color.white.opacity(0.14))
            .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 1.5))
            .frame(width: 24, height: height)
            .position(x: centerX, y: top + height / 2)
    }

    private func mercury(centerX: CGFloat, top: CGFloat, height: CGFloat, level: CGFloat) -> some View {
        let filled = max(4, height * level)
        return Capsule()
            .fill(LinearGradient(colors: [Color(white: 0.95), Color(white: 0.62), Color(white: 0.85)],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(width: 14, height: filled)
            .position(x: centerX, y: top + height - filled / 2)
            .animation(.easeOut(duration: 0.5), value: level)
    }

    private func markView(_ p: Int, width: CGFloat, top: CGFloat, height: CGFloat) -> some View {
        let y = top + height * (1 - fraction(Double(p)))
        let major = p % 20 == 0 || p == 950
        return ZStack {
            Rectangle()
                .fill(Color.white.opacity(0.8))
                .frame(width: major ? 18 : 10, height: 1.5)
                .position(x: width * 0.5 + 22 + (major ? 9 : 5), y: y)
            if major {
                Text("\(p)")
                    .font(.system(size: 11, weight: .medium, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .position(x: width * 0.5 + 62, y: y)
            }
        }
    }

    private func wordsView(width: CGFloat, top: CGFloat, height: CGFloat) -> some View {
        let items: [(String, Double)] = [("Pioggia", 975), ("Variabile", 1000), ("Bello", 1025)]
        return ZStack {
            ForEach(items, id: \.0) { item in
                Text(item.0)
                    .font(.system(size: 12, weight: .regular, design: .serif))
                    .italic()
                    .foregroundStyle(Color.white.opacity(0.75))
                    .position(x: width * 0.5 - 56, y: top + height * (1 - fraction(item.1)))
            }
        }
    }
}

// MARK: - Striscia a zone

struct StripGauge: View {
    let pressure: Double?
    private let low = 950.0
    private let high = 1050.0

    private var fraction: CGFloat {
        guard let p = pressure else { return 0.5 }
        return CGFloat((min(max(p, low), high) - low) / (high - low))
    }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 0.30, green: 0.45, blue: 0.85),
                                                      Color(red: 0.40, green: 0.78, blue: 0.55),
                                                      Color(red: 0.95, green: 0.78, blue: 0.30)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(height: 28)
                        .offset(y: 26)
                    ForEach(0..<11, id: \.self) { i in
                        Rectangle()
                            .fill(Color.white.opacity(0.7))
                            .frame(width: 1.5, height: i % 5 == 0 ? 14 : 8)
                            .offset(x: w * CGFloat(i) / 10 - 0.75, y: 40 - (i % 5 == 0 ? 14 : 8) + 14)
                    }
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.signal)
                        .offset(x: w * fraction - 11, y: 0)
                        .animation(.easeOut(duration: 0.5), value: fraction)
                }
            }
            .frame(height: 60)
            HStack {
                Text("950")
                Spacer()
                Text("1000")
                Spacer()
                Text("1050")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            HStack {
                Text("Pioggia")
                Spacer()
                Text("Variabile")
                Spacer()
                Text("Bello")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Aspetto scelto e selettore

struct BarometerFace: View {
    let model: BarometerModel
    let pressure: Double?
    let unit: PressureUnit
    var enlarged = false

    var body: some View {
        switch model {
        case .aneroid:
            AneroidDial(pressure: pressure, theme: .classic)
                .frame(maxWidth: enlarged ? .infinity : 320)
        case .marine:
            AneroidDial(pressure: pressure, theme: .marine)
                .frame(maxWidth: enlarged ? .infinity : 320)
        case .digital:
            LCDReadout(text: pressure.map { unit.text($0) } ?? "– – –", unit: unit.symbol)
        case .arc:
            ArcGauge(fraction: ((pressure ?? 950) - 950) / 100,
                     valueText: pressure.map { unit.text($0) } ?? "–",
                     unit: unit.symbol,
                     colors: [Color(red: 0.35, green: 0.6, blue: 0.95), Color(red: 0.45, green: 0.85, blue: 0.55), Theme.brass])
                .frame(maxWidth: enlarged ? .infinity : 300)
        case .mercury:
            MercuryColumn(pressure: pressure)
        case .strip:
            StripGauge(pressure: pressure)
                .frame(maxWidth: enlarged ? .infinity : 340)
        }
    }
}

struct BarometerPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var modelRaw: Int
    let pressure: Double?
    let unit: PressureUnit

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(BarometerModel.allCases) { m in
                        Button {
                            modelRaw = m.rawValue
                            UISelectionFeedbackGenerator().selectionChanged()
                            dismiss()
                        } label: {
                            VStack(spacing: 8) {
                                BarometerFace(model: m, pressure: pressure ?? 1013, unit: unit)
                                    .scaleEffect(m == .mercury ? 0.5 : 1)
                                    .frame(height: 150)
                                    .clipped()
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20)
                                            .stroke(Theme.brass, lineWidth: modelRaw == m.rawValue ? 3 : 0)
                                            .padding(-4)
                                    )
                                Text(m.title).font(.headline)
                                Text(m.subtitle).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Modello di barometro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
