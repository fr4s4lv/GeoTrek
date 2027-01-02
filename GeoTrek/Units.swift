import SwiftUI

// MARK: - Dati

struct UnitDef: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let toBase: (Double) -> Double
    let fromBase: (Double) -> Double

    /// Unità lineare: base = valore * fattore + scarto
    init(_ id: String, _ name: String, _ symbol: String, factor: Double, offset: Double = 0) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.toBase = { $0 * factor + offset }
        self.fromBase = { ($0 - offset) / factor }
    }

    /// Unità con conversione non lineare (per esempio il consumo di carburante).
    init(_ id: String, _ name: String, _ symbol: String, toBase: @escaping (Double) -> Double, fromBase: @escaping (Double) -> Double) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.toBase = toBase
        self.fromBase = fromBase
    }
}

struct UnitCategory: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let defaultFrom: String
    let units: [UnitDef]
}

enum UnitCatalog {
    static let length = UnitCategory(id: "length", title: "Lunghezza", symbol: "ruler", defaultFrom: "m", units: [
        UnitDef("km", "Chilometro", "km", factor: 1000),
        UnitDef("hm", "Ettometro", "hm", factor: 100),
        UnitDef("dam", "Decametro", "dam", factor: 10),
        UnitDef("m", "Metro", "m", factor: 1),
        UnitDef("dm", "Decimetro", "dm", factor: 0.1),
        UnitDef("cm", "Centimetro", "cm", factor: 0.01),
        UnitDef("mm", "Millimetro", "mm", factor: 0.001),
        UnitDef("um", "Micrometro", "µm", factor: 1e-6),
        UnitDef("nm", "Nanometro", "nm", factor: 1e-9),
        UnitDef("mi", "Miglio terrestre", "mi", factor: 1609.344),
        UnitDef("nmi", "Miglio nautico", "NM", factor: 1852),
        UnitDef("lea", "Lega terrestre", "lea", factor: 4828.032),
        UnitDef("nlea", "Lega nautica", "lega naut.", factor: 5556),
        UnitDef("cable", "Cavo (1/10 di miglio nautico)", "cavo", factor: 185.2),
        UnitDef("fathom", "Braccio marino (fathom)", "ftm", factor: 1.8288),
        UnitDef("yd", "Iarda", "yd", factor: 0.9144),
        UnitDef("ft", "Piede", "ft", factor: 0.3048),
        UnitDef("in", "Pollice", "in", factor: 0.0254),
        UnitDef("au", "Unità astronomica", "UA", factor: 1.495978707e11),
        UnitDef("ly", "Anno luce", "al", factor: 9.4607304725808e15),
        UnitDef("pc", "Parsec", "pc", factor: 3.0856775814914e16)
    ])

    static let mass = UnitCategory(id: "mass", title: "Peso", symbol: "scalemass", defaultFrom: "kg", units: [
        UnitDef("t", "Tonnellata", "t", factor: 1000),
        UnitDef("q", "Quintale", "q", factor: 100),
        UnitDef("kg", "Chilogrammo", "kg", factor: 1),
        UnitDef("hg", "Ettogrammo", "hg", factor: 0.1),
        UnitDef("dag", "Decagrammo", "dag", factor: 0.01),
        UnitDef("g", "Grammo", "g", factor: 0.001),
        UnitDef("dg", "Decigrammo", "dg", factor: 1e-4),
        UnitDef("cg", "Centigrammo", "cg", factor: 1e-5),
        UnitDef("mg", "Milligrammo", "mg", factor: 1e-6),
        UnitDef("ug", "Microgrammo", "µg", factor: 1e-9),
        UnitDef("ct", "Carato", "ct", factor: 0.0002),
        UnitDef("lb", "Libbra", "lb", factor: 0.45359237),
        UnitDef("oz", "Oncia", "oz", factor: 0.028349523125),
        UnitDef("ozt", "Oncia troy", "oz t", factor: 0.0311034768),
        UnitDef("st", "Stone", "st", factor: 6.35029318),
        UnitDef("ston", "Tonnellata corta (USA)", "short ton", factor: 907.18474),
        UnitDef("lton", "Tonnellata lunga (UK)", "long ton", factor: 1016.0469088),
        UnitDef("gr", "Grano", "gr", factor: 6.479891e-5)
    ])

    static let volume = UnitCategory(id: "volume", title: "Capacità", symbol: "drop", defaultFrom: "l", units: [
        UnitDef("m3", "Metro cubo", "m³", factor: 1000),
        UnitDef("hl", "Ettolitro", "hL", factor: 100),
        UnitDef("dal", "Decalitro", "daL", factor: 10),
        UnitDef("l", "Litro", "L", factor: 1),
        UnitDef("dl", "Decilitro", "dL", factor: 0.1),
        UnitDef("cl", "Centilitro", "cL", factor: 0.01),
        UnitDef("ml", "Millilitro", "mL", factor: 0.001),
        UnitDef("ul", "Microlitro", "µL", factor: 1e-6),
        UnitDef("galus", "Gallone USA", "gal US", factor: 3.785411784),
        UnitDef("galuk", "Gallone britannico", "gal UK", factor: 4.54609),
        UnitDef("qtus", "Quarto USA", "qt US", factor: 0.946352946),
        UnitDef("ptus", "Pinta USA", "pt US", factor: 0.473176473),
        UnitDef("ptuk", "Pinta britannica", "pt UK", factor: 0.56826125),
        UnitDef("cup", "Tazza USA", "cup", factor: 0.2365882365),
        UnitDef("floz", "Oncia fluida USA", "fl oz US", factor: 0.0295735295625),
        UnitDef("flozuk", "Oncia fluida britannica", "fl oz UK", factor: 0.0284130625),
        UnitDef("tbsp", "Cucchiaio (15 mL)", "cucchiaio", factor: 0.015),
        UnitDef("tsp", "Cucchiaino (5 mL)", "cucchiaino", factor: 0.005),
        UnitDef("bbl", "Barile di petrolio", "bbl", factor: 158.987294928),
        UnitDef("ft3", "Piede cubo", "ft³", factor: 28.316846592),
        UnitDef("in3", "Pollice cubo", "in³", factor: 0.016387064),
        UnitDef("yd3", "Iarda cuba", "yd³", factor: 764.554857984)
    ])

    static let area = UnitCategory(id: "area", title: "Area", symbol: "square.dashed", defaultFrom: "m2", units: [
        UnitDef("km2", "Chilometro quadrato", "km²", factor: 1e6),
        UnitDef("ha", "Ettaro", "ha", factor: 1e4),
        UnitDef("are", "Ara", "a", factor: 100),
        UnitDef("m2", "Metro quadrato", "m²", factor: 1),
        UnitDef("dm2", "Decimetro quadrato", "dm²", factor: 0.01),
        UnitDef("cm2", "Centimetro quadrato", "cm²", factor: 1e-4),
        UnitDef("mm2", "Millimetro quadrato", "mm²", factor: 1e-6),
        UnitDef("mi2", "Miglio quadrato", "mi²", factor: 2589988.110336),
        UnitDef("ac", "Acro", "ac", factor: 4046.8564224),
        UnitDef("yd2", "Iarda quadrata", "yd²", factor: 0.83612736),
        UnitDef("ft2", "Piede quadrato", "ft²", factor: 0.09290304),
        UnitDef("in2", "Pollice quadrato", "in²", factor: 0.00064516)
    ])

    static let speed = UnitCategory(id: "speed", title: "Velocità", symbol: "speedometer", defaultFrom: "kmh", units: [
        UnitDef("ms", "Metri al secondo", "m/s", factor: 1),
        UnitDef("kmh", "Chilometri all'ora", "km/h", factor: 1.0 / 3.6),
        UnitDef("mph", "Miglia all'ora", "mph", factor: 0.44704),
        UnitDef("kn", "Nodi", "nodi", factor: 1852.0 / 3600.0),
        UnitDef("fts", "Piedi al secondo", "ft/s", factor: 0.3048),
        UnitDef("kms", "Chilometri al secondo", "km/s", factor: 1000),
        UnitDef("mach", "Mach (livello del mare, 15 °C)", "Mach", factor: 340.29),
        UnitDef("c", "Velocità della luce", "c", factor: 299792458)
    ])

    static let pressure = UnitCategory(id: "pressure", title: "Pressione", symbol: "gauge.with.dots.needle.bottom.50percent", defaultFrom: "hpa", units: [
        UnitDef("pa", "Pascal", "Pa", factor: 1),
        UnitDef("hpa", "Ettopascal", "hPa", factor: 100),
        UnitDef("mbar", "Millibar", "mbar", factor: 100),
        UnitDef("kpa", "Chilopascal", "kPa", factor: 1000),
        UnitDef("mpa", "Megapascal", "MPa", factor: 1e6),
        UnitDef("bar", "Bar", "bar", factor: 1e5),
        UnitDef("atm", "Atmosfera", "atm", factor: 101325),
        UnitDef("mmhg", "Millimetri di mercurio", "mmHg", factor: 133.322387415),
        UnitDef("torr", "Torr", "Torr", factor: 133.3223684211),
        UnitDef("inhg", "Pollici di mercurio", "inHg", factor: 3386.389),
        UnitDef("psi", "Libbre per pollice quadrato", "psi", factor: 6894.757293168),
        UnitDef("kgf", "Chilogrammo-forza per cm²", "kgf/cm²", factor: 98066.5),
        UnitDef("mmh2o", "Millimetri di colonna d'acqua", "mmH₂O", factor: 9.80665)
    ])

    static let temperature = UnitCategory(id: "temperature", title: "Temperatura", symbol: "thermometer.medium", defaultFrom: "c", units: [
        UnitDef("c", "Gradi Celsius", "°C", factor: 1, offset: 273.15),
        UnitDef("f", "Gradi Fahrenheit", "°F", factor: 5.0 / 9.0, offset: 459.67 * 5.0 / 9.0),
        UnitDef("k", "Kelvin", "K", factor: 1),
        UnitDef("r", "Gradi Rankine", "°R", factor: 5.0 / 9.0)
    ])

    static let energy = UnitCategory(id: "energy", title: "Energia", symbol: "bolt", defaultFrom: "kcal", units: [
        UnitDef("j", "Joule", "J", factor: 1),
        UnitDef("kj", "Chilojoule", "kJ", factor: 1000),
        UnitDef("cal", "Caloria", "cal", factor: 4.184),
        UnitDef("kcal", "Chilocaloria", "kcal", factor: 4184),
        UnitDef("wh", "Wattora", "Wh", factor: 3600),
        UnitDef("kwh", "Chilowattora", "kWh", factor: 3.6e6),
        UnitDef("btu", "BTU", "BTU", factor: 1055.05585262),
        UnitDef("ftlb", "Piede-libbra", "ft·lbf", factor: 1.3558179483314),
        UnitDef("ev", "Elettronvolt", "eV", factor: 1.602176634e-19),
        UnitDef("tep", "Tonnellata equivalente di petrolio", "tep", factor: 4.1868e10)
    ])

    static let power = UnitCategory(id: "power", title: "Potenza", symbol: "engine.combustion", defaultFrom: "kw", units: [
        UnitDef("w", "Watt", "W", factor: 1),
        UnitDef("kw", "Chilowatt", "kW", factor: 1000),
        UnitDef("mw", "Megawatt", "MW", factor: 1e6),
        UnitDef("cv", "Cavallo vapore (CV)", "CV", factor: 735.49875),
        UnitDef("hp", "Horsepower (hp)", "hp", factor: 745.69987158227),
        UnitDef("btuh", "BTU all'ora", "BTU/h", factor: 0.29307107),
        UnitDef("kcalh", "Chilocalorie all'ora", "kcal/h", factor: 1.163)
    ])

    static let angle = UnitCategory(id: "angle", title: "Angolo", symbol: "angle", defaultFrom: "deg", units: [
        UnitDef("deg", "Grado sessagesimale", "°", factor: 1),
        UnitDef("min", "Primo d'arco", "′", factor: 1.0 / 60.0),
        UnitDef("sec", "Secondo d'arco", "″", factor: 1.0 / 3600.0),
        UnitDef("rad", "Radiante", "rad", factor: 180.0 / Double.pi),
        UnitDef("gon", "Grado centesimale (gon)", "gon", factor: 0.9),
        UnitDef("turn", "Giro", "giro", factor: 360),
        UnitDef("mil", "Millesimo NATO", "mil", factor: 0.05625),
        UnitDef("point", "Quarta di bussola", "quarta", factor: 11.25)
    ])

    static let time = UnitCategory(id: "time", title: "Tempo", symbol: "clock", defaultFrom: "h", units: [
        UnitDef("ms", "Millisecondo", "ms", factor: 1e-3),
        UnitDef("s", "Secondo", "s", factor: 1),
        UnitDef("min", "Minuto", "min", factor: 60),
        UnitDef("h", "Ora", "h", factor: 3600),
        UnitDef("d", "Giorno", "giorni", factor: 86400),
        UnitDef("w", "Settimana", "sett.", factor: 604800),
        UnitDef("mo", "Mese medio", "mesi", factor: 2629746),
        UnitDef("y", "Anno", "anni", factor: 31557600)
    ])

    static let fuel = UnitCategory(id: "fuel", title: "Consumo", symbol: "fuelpump", defaultFrom: "l100", units: [
        UnitDef("l100", "Litri ogni 100 km", "L/100 km", factor: 1),
        UnitDef("kml", "Chilometri per litro", "km/L", toBase: { 100 / $0 }, fromBase: { 100 / $0 }),
        UnitDef("mpgus", "Miglia per gallone USA", "mpg US", toBase: { 235.214583 / $0 }, fromBase: { 235.214583 / $0 }),
        UnitDef("mpguk", "Miglia per gallone UK", "mpg UK", toBase: { 282.480936 / $0 }, fromBase: { 282.480936 / $0 })
    ])

    static let data = UnitCategory(id: "data", title: "Dati", symbol: "externaldrive", defaultFrom: "mb", units: [
        UnitDef("b", "Byte", "B", factor: 1),
        UnitDef("kb", "Kilobyte", "kB", factor: 1e3),
        UnitDef("mb", "Megabyte", "MB", factor: 1e6),
        UnitDef("gb", "Gigabyte", "GB", factor: 1e9),
        UnitDef("tb", "Terabyte", "TB", factor: 1e12),
        UnitDef("kib", "Kibibyte", "KiB", factor: 1024),
        UnitDef("mib", "Mebibyte", "MiB", factor: 1_048_576),
        UnitDef("gib", "Gibibyte", "GiB", factor: 1_073_741_824)
    ])

    static let grade = UnitCategory(id: "grade", title: "Pendenza", symbol: "triangle", defaultFrom: "pct", units: [
        UnitDef("pct", "Percentuale", "%", factor: 1),
        UnitDef("deg", "Gradi", "°", toBase: { tan($0 * .pi / 180) * 100 }, fromBase: { atan($0 / 100) * 180 / .pi }),
        UnitDef("ratio", "Rapporto 1 su n", "1:n", toBase: { 100 / $0 }, fromBase: { 100 / $0 }),
        UnitDef("mil", "Metri ogni 100 m", "m/100 m", factor: 1)
    ])

    static let pace = UnitCategory(id: "pace", title: "Ritmo", symbol: "figure.run", defaultFrom: "minkm", units: [
        UnitDef("minkm", "Minuti al chilometro", "min/km", toBase: { 60 / $0 }, fromBase: { 60 / $0 }),
        UnitDef("kmh2", "Chilometri orari", "km/h", factor: 1),
        UnitDef("ms2", "Metri al secondo", "m/s", factor: 3.6),
        UnitDef("minmi", "Minuti al miglio", "min/mi", toBase: { 60 * 1.609344 / $0 }, fromBase: { 60 * 1.609344 / $0 }),
        UnitDef("mph2", "Miglia orarie", "mph", factor: 1.609344)
    ])

    static let cooking = UnitCategory(id: "cooking", title: "Cucina", symbol: "fork.knife", defaultFrom: "ml", units: [
        UnitDef("ml", "Millilitro", "mL", factor: 1),
        UnitDef("cl", "Centilitro", "cL", factor: 10),
        UnitDef("dl", "Decilitro", "dL", factor: 100),
        UnitDef("l2", "Litro", "L", factor: 1000),
        UnitDef("tsp", "Cucchiaino", "cucchiaino", factor: 5),
        UnitDef("tbsp", "Cucchiaio", "cucchiaio", factor: 15),
        UnitDef("cafe", "Tazzina da caffè", "tazzina", factor: 50),
        UnitDef("glass", "Bicchiere", "bicchiere", factor: 200),
        UnitDef("cupus", "Tazza USA", "cup", factor: 236.588),
        UnitDef("floz", "Oncia liquida USA", "fl oz", factor: 29.5735),
        UnitDef("pint", "Pinta USA", "pt", factor: 473.176)
    ])

    static let categories: [UnitCategory] = [
        length, mass, volume, area, speed, pressure, temperature, energy, power, angle, time, fuel, data, grade, pace, cooking
    ]
}

// MARK: - Formattazione

private enum ValueFormat {
    static let plain: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.numberStyle = .decimal
        f.usesSignificantDigits = true
        f.minimumSignificantDigits = 1
        f.maximumSignificantDigits = 8
        return f
    }()

    static let scientific: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.numberStyle = .scientific
        f.usesSignificantDigits = true
        f.minimumSignificantDigits = 1
        f.maximumSignificantDigits = 6
        return f
    }()
}

func formatConverted(_ v: Double) -> String {
    guard v.isFinite else { return "–" }
    if v == 0 { return "0" }
    let a = abs(v)
    let f = (a >= 1e-4 && a < 1e12) ? ValueFormat.plain : ValueFormat.scientific
    return f.string(from: NSNumber(value: v)) ?? "\(v)"
}

// MARK: - Schermata

struct UnitConverterView: View {
    @AppStorage("unitCategory") private var categoryID = "length"
    @State private var fromID = "m"
    @State private var text = "1"
    @State private var copied: String?

    private var category: UnitCategory {
        UnitCatalog.categories.first { $0.id == categoryID } ?? UnitCatalog.categories[0]
    }

    private var fromUnit: UnitDef {
        category.units.first { $0.id == fromID } ?? category.units[0]
    }

    private var value: Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                chips
                inputCard
                resultsCard
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Convertitore")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !category.units.contains(where: { $0.id == fromID }) { fromID = category.defaultFrom }
        }
        .overlay(alignment: .bottom) {
            if let copied {
                Text("Copiato: \(copied)")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThickMaterial, in: Capsule())
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(UnitCatalog.categories) { c in
                    let selected = c.id == categoryID
                    Button {
                        categoryID = c.id
                        fromID = c.defaultFrom
                    } label: {
                        Label(c.title, systemImage: c.symbol)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(selected ? Theme.brass : Color.white.opacity(0.08)))
                            .foregroundStyle(selected ? Color.black : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Da convertire").font(.footnote).foregroundStyle(.secondary)
            HStack {
                TextField("Valore", text: $text)
                    .keyboardType(.numbersAndPunctuation)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Menu {
                    Picker("Unità di partenza", selection: $fromID) {
                        ForEach(category.units) { u in
                            Text("\(u.name) (\(u.symbol))").tag(u.id)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(fromUnit.symbol).font(.headline)
                        Image(systemName: "chevron.up.chevron.down").font(.caption)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity(0.1)))
                }
            }
            Text(fromUnit.name).font(.caption).foregroundStyle(Theme.brass)
        }
        .card()
    }

    private var resultsCard: some View {
        VStack(spacing: 0) {
            if let v = value {
                let base = fromUnit.toBase(v)
                ForEach(category.units.filter { $0.id != fromID }) { u in
                    let out = formatConverted(u.fromBase(base))
                    Button {
                        UIPasteboard.general.string = out
                        flash("\(out) \(u.symbol)")
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(u.name).font(.subheadline)
                                Text(u.symbol).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(out)
                                .font(.system(.body, design: .rounded, weight: .medium))
                                .monospacedDigit()
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Color.white.opacity(0.08))
                }
            } else {
                Text("Scrivi un numero per vedere le conversioni.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
        }
        .card()
    }

    private func flash(_ text: String) {
        withAnimation { copied = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation { copied = nil }
        }
    }
}
