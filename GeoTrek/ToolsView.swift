import SwiftUI

struct ToolsView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Su iPad i riquadri sono più grandi, per riempire lo schermo.
    private var regular: Bool { sizeClass == .regular }
    private var k: CGFloat { regular ? 1.75 : 1 }

    private struct Tool: Identifiable {
        let id: String
        let title: String
        var short: String? = nil      // nome breve per i riquadri piccoli
        let hint: String
        let symbol: String
        var tint: Color? = nil        // colore diverso da quello del gruppo (es. emergenza)
        var label: String { short ?? title }
    }

    /// Righe di un gruppo: riquadri grandi, uno grande + due larghi, oppure piccoli.
    private enum Row {
        case pair(Tool, Tool)
        case featured(Tool, [Tool])
        case small([Tool])
    }

    private struct ToolGroup: Identifiable {
        let id: String
        let tint: Color
        let rows: [Row]
    }

    private static let blue = Color(red: 0.36, green: 0.61, blue: 0.84)
    private static let green = Color(red: 0.42, green: 0.75, blue: 0.54)
    private static let violet = Color(red: 0.61, green: 0.54, blue: 0.88)

    private let groups: [ToolGroup] = [
        ToolGroup(id: "Meteo e quota", tint: ToolsView.blue, rows: [
            .pair(
                Tool(id: "baro", title: "Barometro", hint: "Pressione e tendenza", symbol: "gauge.with.dots.needle.bottom.50percent"),
                Tool(id: "weather", title: "Previsione dal barometro", short: "Previsione", hint: "Tendenza del tempo", symbol: "cloud.bolt.rain.fill"))
        ]),
        ToolGroup(id: "Posizione, movimento, sicurezza", tint: Theme.brass, rows: [
            .featured(
                Tool(id: "find", title: "Ritrova", hint: "Torna a un punto o ripercorri il tragitto", symbol: "location.north.circle.fill"),
                [Tool(id: "coords", title: "Formati di coordinate", short: "Coordinate", hint: "UTM, MGRS, Plus Code", symbol: "mappin.and.ellipse"),
                 Tool(id: "distance", title: "Distanza", hint: "Con GPS o contapassi", symbol: "figure.walk")]),
            .pair(
                Tool(id: "map", title: "Mappa", hint: "Carte anche senza rete", symbol: "map.fill"),
                Tool(id: "route", title: "Rotta", hint: "Segui una direzione", symbol: "location.north.line.fill")),
            .small([
                Tool(id: "speed", title: "Tachimetro", hint: "", symbol: "speedometer"),
                Tool(id: "sos", title: "Emergenza", short: "SOS", hint: "", symbol: "cross.case.fill", tint: Theme.signal),
                Tool(id: "accel", title: "Accelerometro e giroscopio", short: "Accel. e giro", hint: "", symbol: "waveform.path.ecg")])
        ]),
        ToolGroup(id: "Misure", tint: ToolsView.green, rows: [
            .small([
                Tool(id: "level", title: "Livella", hint: "", symbol: "level"),
                Tool(id: "incl", title: "Inclinometro", hint: "", symbol: "angle"),
                Tool(id: "measure", title: "Metro", hint: "", symbol: "ruler"),
                Tool(id: "units", title: "Convertitore", hint: "", symbol: "arrow.left.arrow.right")])
        ]),
        ToolGroup(id: "Cielo", tint: ToolsView.violet, rows: [
            .pair(
                Tool(id: "moon", title: "Luna", hint: "Fasi, mappa e crateri", symbol: "moonphase.waxing.gibbous"),
                Tool(id: "stars", title: "Stelle e costellazioni", short: "Stelle", hint: "88 costellazioni, \(StarCatalog.all.count) stelle", symbol: "sparkles")),
            .pair(
                Tool(id: "tonight", title: "Stasera nel cielo", short: "Stasera", hint: "Pianeti, Luna, ISS", symbol: "moon.stars.fill"),
                Tool(id: "events", title: "Eclissi, congiunzioni e meteore", short: "Eventi", hint: "Calendario del cielo", symbol: "calendar.badge.clock")),
            .pair(
                Tool(id: "sun", title: "Sole", hint: "Alba, tramonto, crepuscoli", symbol: "sunrise.fill"),
                Tool(id: "light", title: "Luce del giorno", short: "Luce", hint: "Ora dorata e ora blu", symbol: "sun.horizon.fill")),
            .small([
                Tool(id: "planets", title: "Pianeti", hint: "", symbol: "globe.europe.africa"),
                Tool(id: "planetarium", title: "Planetario", hint: "", symbol: "moon.stars"),
                Tool(id: "sextant", title: "Sestante", hint: "", symbol: "scope")]),
            .small([
                Tool(id: "sundial", title: "Meridiana", hint: "", symbol: "sun.max"),
                Tool(id: "astrolabe", title: "Astrolabio", hint: "", symbol: "circle.hexagongrid"),
                Tool(id: "astro", title: "Astrologia", hint: "", symbol: "circle.grid.cross"),
                Tool(id: "almanac", title: "Almanacco", hint: "", symbol: "calendar")])
        ])
    ]

    @ViewBuilder
    private func destination(_ id: String) -> some View {
        switch id {
        case "baro": BarometerView()
        case "speed": SpeedometerView()
        case "distance": DistanceView()
        case "level": LevelView()
        case "incl": InclinometerView()
        case "accel": AccelerometerView()
        case "units": UnitConverterView()
        case "sextant": SextantView()
        case "astrolabe": AstrolabeView()
        case "almanac": AlmanacView()
        case "planetarium": PlanetariumView()
        case "tonight": SkyEventsHubView(start: 0)
        case "events": SkyEventsHubView(start: 1)
        case "stars": StarsHubView()
        case "moon": MoonHubView()
        case "planets": PlanetsHubView()
        case "astro": AstrologyView()
        case "sun": SunView()
        case "sundial": SundialView()
        case "weather": WeatherOutlookView()
        case "find": FindHubView()
        case "coords": CoordinateFormatsView()
        case "sos": EmergencyView()
        case "map": OfflineMapView()
        case "route": RouteView()
        case "light": LightView()
        default: MeasureView()
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20 * (regular ? 1.3 : 1)) {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 10 * k) {
                            Text(group.id)
                                .font(regular ? .title3.weight(.semibold) : .footnote.weight(.semibold))
                                .foregroundStyle(group.tint)
                                .padding(.horizontal, 4)
                            ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                                rowView(row, tint: group.tint)
                            }
                        }
                    }
                }
                .padding(regular ? 24 : 16)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Strumenti")
        }
    }

    // MARK: Sfumature

    private func tools(in row: Row) -> [Tool] {
        switch row {
        case .pair(let a, let b): return [a, b]
        case .featured(let h, let o): return [h] + o
        case .small(let t): return t
        }
    }

    /// Posizione di ogni strumento nel proprio gruppo: serve a variare leggermente la tinta.
    private var order: [String: Int] {
        var d: [String: Int] = [:]
        for g in groups {
            var i = 0
            for r in g.rows { for t in tools(in: r) { d[t.id] = i; i += 1 } }
        }
        return d
    }

    private func color(_ tool: Tool, _ tint: Color) -> Color {
        if let c = tool.tint { return c }
        let i = order[tool.id] ?? 0
        return tint.shifted(hue: (Double(i % 6) - 2.5) * 0.022, brightness: (i % 2 == 0) ? 0.04 : -0.03)
    }

    // MARK: Righe e riquadri

    @ViewBuilder
    private func rowView(_ row: Row, tint: Color) -> some View {
        switch row {
        case .pair(let a, let b):
            HStack(spacing: 10 * k) {
                bigTile(a, tint: tint)
                bigTile(b, tint: tint)
            }
        case .featured(let hero, let others):
            HStack(spacing: 10 * k) {
                bigTile(hero, tint: tint)
                VStack(spacing: 10 * k) {
                    ForEach(others) { wideTile($0, tint: tint) }
                }
            }
            .frame(height: 118 * k)
        case .small(let tools):
            HStack(spacing: 10 * k) {
                ForEach(tools) { smallTile($0, tint: tint) }
            }
        }
    }

    private func tile<Content: View>(_ tool: Tool, tint: Color, @ViewBuilder content: () -> Content) -> some View {
        let c = color(tool, tint)
        let shape = RoundedRectangle(cornerRadius: 18 * (regular ? 1.3 : 1), style: .continuous)
        return NavigationLink {
            destination(tool.id)
        } label: {
            content()
                .background(shape.fill(LinearGradient(colors: [c.opacity(0.40), c.opacity(0.10)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(shape.strokeBorder(LinearGradient(colors: [c.opacity(0.55), c.opacity(0.15)],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing)))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityHint(tool.hint)
    }

    private func icon(_ tool: Tool, _ c: Color, size: CGFloat) -> some View {
        Image(systemName: tool.symbol)
            .accessibilityHidden(true)
            .font(.system(size: size))
            .foregroundStyle(LinearGradient(colors: [c.shifted(hue: 0, brightness: 0.22), c],
                                            startPoint: .top, endPoint: .bottom))
    }

    private func bigTile(_ tool: Tool, tint: Color) -> some View {
        let c = color(tool, tint)
        return tile(tool, tint: tint) {
            VStack(alignment: .leading, spacing: 4 * k) {
                icon(tool, c, size: 34 * k)
                    .frame(height: 40 * k, alignment: .leading)
                Spacer(minLength: 0)
                Text(tool.label).font(regular ? .title2.weight(.semibold) : .headline).lineLimit(1).minimumScaleFactor(0.8)
                Text(tool.hint).font(regular ? .callout : .caption2).foregroundStyle(.secondary).lineLimit(2)
            }
            .padding(12 * k)
            .frame(maxWidth: .infinity, minHeight: 118 * k, alignment: .topLeading)
        }
    }

    private func wideTile(_ tool: Tool, tint: Color) -> some View {
        let c = color(tool, tint)
        return tile(tool, tint: tint) {
            HStack(spacing: 10 * k) {
                icon(tool, c, size: 20 * k)
                    .frame(width: 28 * k)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tool.label).font(regular ? .title3.weight(.semibold) : .subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(tool.hint).font(regular ? .callout : .caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10 * k)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func smallTile(_ tool: Tool, tint: Color) -> some View {
        let c = color(tool, tint)
        return tile(tool, tint: tint) {
            VStack(spacing: 6 * k) {
                icon(tool, c, size: 22 * k)
                Text(tool.label)
                    .font(regular ? .body : .caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.vertical, 12 * k)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 74 * k)
        }
    }
}

extension Color {
    /// Stessa tinta con una piccola variazione di tonalità e luminosità (per le sfumature).
    func shifted(hue dh: Double, brightness db: Double = 0) -> Color {
        let ui = UIColor(self)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let nh = ((Double(h) + dh).truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1)
        return Color(hue: nh, saturation: Double(s), brightness: min(1, max(0, Double(b) + db)), opacity: Double(a))
    }
}
