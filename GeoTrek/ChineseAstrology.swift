import SwiftUI

// MARK: - Calcolo dell'oroscopo cinese

struct ChinesePillar {
    let stem: Int       // 0…9
    let branch: Int     // 0…11
    var stemChar: String { ChineseAstrology.stemChars[stem] }
    var branchChar: String { ChineseAstrology.branchChars[branch] }
    var stemElement: Int { stem / 2 }
    var branchElement: Int { ChineseAstrology.branchElements[branch] }
    var isYang: Bool { stem % 2 == 0 }
}

struct ChineseReading {
    // anno lunare (popolare)
    let animal: Int
    let yearStem: Int
    let lunarYear: Int           // anno gregoriano in cui cade il Capodanno
    let lunarMonth: Int
    let lunarDay: Int
    let leapMonth: Bool
    let newYear: Date?
    // quattro pilastri (BaZi)
    let year: ChinesePillar
    let month: ChinePillarBox
    let day: ChinePillarBox
    let hour: ChinePillarBox
    var pillars: [ChinePillarBox] { [hour, day, month, ChinePillarBox(year)] }
    let elementCount: [Int]      // 5 elementi: legno, fuoco, terra, metallo, acqua
}

struct ChinePillarBox {
    let pillar: ChinesePillar
    init(_ p: ChinesePillar) { pillar = p }
    init(stem: Int, branch: Int) { pillar = ChinesePillar(stem: stem, branch: branch) }
}

enum ChineseAstrology {
    static let stemChars = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
    static let stemPinyin = ["Jiǎ", "Yǐ", "Bǐng", "Dīng", "Wù", "Jǐ", "Gēng", "Xīn", "Rén", "Guǐ"]
    static let branchChars = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
    static let branchPinyin = ["Zǐ", "Chǒu", "Yín", "Mǎo", "Chén", "Sì", "Wǔ", "Wèi", "Shēn", "Yǒu", "Xū", "Hài"]
    static let animals = ["Topo", "Bue", "Tigre", "Coniglio", "Drago", "Serpente", "Cavallo", "Capra", "Scimmia", "Gallo", "Cane", "Maiale"]
    static let animalEmoji = ["🐀", "🐂", "🐅", "🐇", "🐉", "🐍", "🐎", "🐐", "🐒", "🐓", "🐕", "🐖"]
    static let elements = ["Legno", "Fuoco", "Terra", "Metallo", "Acqua"]
    static let elementGlyph = ["木", "火", "土", "金", "水"]
    /// elemento di ogni ramo terrestre (0 legno, 1 fuoco, 2 terra, 3 metallo, 4 acqua)
    static let branchElements = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4]

    static let traits: [String] = [
        "Intelligente, adattabile e pieno di risorse; socievole e attento alle occasioni. Nella tradizione è l'inizio del ciclo: la prontezza di chi sa cavarsela.",
        "Paziente, metodico e affidabile; persevera con tenacia e ama il lavoro ben fatto. Simbolo della terra coltivata e della costanza.",
        "Coraggioso, carismatico e passionale; ama l'azione e non teme le sfide. Nella tradizione è il guardiano contro le sventure.",
        "Gentile, diplomatico e riservato; cerca l'armonia e la quiete, con gusto per le cose belle. Associato alla prudenza e alla buona sorte.",
        "Energico, ambizioso e generoso; ha fiducia in sé e attira l'attenzione. È l'unico animale mitico del ciclo, emblema di potenza e fortuna.",
        "Riflessivo, intuitivo ed elegante; osserva a lungo prima di agire. Nella tradizione è legato alla saggezza e al fascino misterioso.",
        "Libero, vivace e socievole; ama il movimento, i viaggi e l'indipendenza. Simbolo di slancio e di resistenza.",
        "Sensibile, creativo e pacifico; ama la compagnia e le arti, e cerca ambienti sereni. Associato alla gentilezza e alla fantasia.",
        "Curioso, ingegnoso e brillante; impara in fretta e ama giocare con le idee. Nella tradizione è l'astuzia che risolve i problemi.",
        "Preciso, laborioso e sincero; attento ai dettagli, ama l'ordine e dice ciò che pensa. Simbolo di puntualità e di cura.",
        "Leale, onesto e protettivo; ha un forte senso di giustizia e della parola data. Emblema di fedeltà.",
        "Generoso, sincero e conviviale; ama il comfort e gli affetti, e dà fiducia con facilità. Nella tradizione richiama abbondanza e serenità."
    ]

    static let elementText: [String] = [
        "Legno: crescita, slancio, flessibilità e creatività; stagione primavera, direzione est.",
        "Fuoco: calore, entusiasmo, espressività e dinamismo; stagione estate, direzione sud.",
        "Terra: concretezza, equilibrio, cura e stabilità; il centro, il passaggio fra le stagioni.",
        "Metallo: rigore, determinazione, chiarezza e disciplina; stagione autunno, direzione ovest.",
        "Acqua: intuito, adattabilità, comunicazione e profondità; stagione inverno, direzione nord."
    ]

    // MARK: Affinità tra animali

    static func trine(_ a: Int) -> [Int] { [a, (a + 4) % 12, (a + 8) % 12] }
    static func secretFriend(_ a: Int) -> Int {
        // sei armonie: Topo–Bue, Tigre–Maiale, Coniglio–Cane, Drago–Gallo, Serpente–Scimmia, Cavallo–Capra
        let pairs = [(0, 1), (2, 11), (3, 10), (4, 9), (5, 8), (6, 7)]
        for p in pairs { if p.0 == a { return p.1 }; if p.1 == a { return p.0 } }
        return a
    }
    static func clash(_ a: Int) -> Int { (a + 6) % 12 }

    // MARK: Calcolo

    static func reading(for date: Date, in tz: TimeZone) -> ChineseReading {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = tz
        let gc = gregorian.dateComponents([.year, .month, .day, .hour], from: date)

        // anno, mese e giorno lunari (calendario cinese di Foundation)
        var chinese = Calendar(identifier: .chinese)
        chinese.timeZone = tz
        let cc = chinese.dateComponents([.era, .year, .month, .day], from: date)
        let cycleYear = cc.year ?? 1                       // 1…60 nel ciclo sessagenario
        let animal = ((cycleYear - 1) % 12 + 12) % 12
        let yearStem = ((cycleYear - 1) % 10 + 10) % 10
        var newYear: Date?
        var newYearComponents = DateComponents()
        newYearComponents.era = cc.era
        newYearComponents.year = cc.year
        newYearComponents.month = 1
        newYearComponents.day = 1
        newYear = chinese.date(from: newYearComponents)
        var lunarGregorianYear = gc.year ?? 2000
        if let ny = newYear { lunarGregorianYear = gregorian.component(.year, from: ny) }
        let leap = (cc.isLeapMonth ?? false)

        // ora civile senza ora legale
        var adjusted = date
        if tz.isDaylightSavingTime(for: date) { adjusted = date.addingTimeInterval(-tz.daylightSavingTimeOffset(for: date)) }
        let hourComponents = gregorian.dateComponents([.hour], from: adjusted)
        let hour = hourComponents.hour ?? 12

        // quattro pilastri
        let jd = Astro.julianDate(date)
        let sunLongitude = Astrology.longitude(of: .sun, jd: jd)
        var baziYear = gc.year ?? 2000
        if (gc.month ?? 1) <= 2 && sunLongitude < 315 && sunLongitude > 200 { baziYear -= 1 }
        let ys = (((baziYear - 4) % 10) + 10) % 10
        let yb = (((baziYear - 4) % 12) + 12) % 12
        let yearPillar = ChinesePillar(stem: ys, branch: yb)

        var offset = sunLongitude - 315
        while offset < 0 { offset += 360 }
        let monthIndex = Int(offset / 30) % 12
        let monthBranch = (2 + monthIndex) % 12
        let monthStem = (((ys % 5) * 2 + 2) + monthIndex) % 10

        let jdn = julianDayNumber(year: gc.year ?? 2000, month: gc.month ?? 1, day: gc.day ?? 1)
        let dayIndex = (((jdn - 2451545 + 54) % 60) + 60) % 60
        let dayStem = dayIndex % 10
        let dayBranch = dayIndex % 12

        let hourBranch = ((hour + 1) / 2) % 12
        let hourStem = ((dayStem % 5) * 2 + hourBranch) % 10

        let mp = ChinePillarBox(stem: monthStem, branch: monthBranch)
        let dp = ChinePillarBox(stem: dayStem, branch: dayBranch)
        let hp = ChinePillarBox(stem: hourStem, branch: hourBranch)

        var counts = [0, 0, 0, 0, 0]
        for p in [yearPillar, mp.pillar, dp.pillar, hp.pillar] {
            counts[p.stemElement] += 1
            counts[p.branchElement] += 1
        }

        return ChineseReading(animal: animal, yearStem: yearStem, lunarYear: lunarGregorianYear,
                              lunarMonth: cc.month ?? 1, lunarDay: cc.day ?? 1, leapMonth: leap, newYear: newYear,
                              year: yearPillar, month: mp, day: dp, hour: hp, elementCount: counts)
    }

    private static func julianDayNumber(year: Int, month: Int, day: Int) -> Int {
        let a = (14 - month) / 12
        let y = year + 4800 - a
        let m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }
}

// MARK: - Schede

struct ChineseHoroscopeCards: View {
    let date: Date
    let tz: TimeZone

    private var r: ChineseReading { ChineseAstrology.reading(for: date, in: tz) }

    var body: some View {
        let reading = r
        VStack(spacing: 14) {
            animalCard(reading)
            pillarsCard(reading)
            elementsCard(reading)
            affinityCard(reading)
            Text("L'animale è quello dell'anno lunare (il Capodanno cinese cade fra il 21 gennaio e il 20 febbraio). I quattro pilastri usano invece i termini solari: l'anno cambia a Lichun (circa 4 febbraio), il mese al passaggio del Sole ogni 30° di longitudine, il giorno a mezzanotte; l'ora è quella civile senza ora legale, non il tempo solare vero. Chi nasce vicino a un confine controlli con un esperto. Tutto ciò è tradizione culturale, senza riscontro scientifico.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func animalCard(_ r: ChineseReading) -> some View {
        let yangYin = r.yearStem % 2 == 0 ? "Yang" : "Yin"
        let element = ChineseAstrology.elements[r.yearStem / 2]
        return VStack(alignment: .leading, spacing: 10) {
            Text("Oroscopo cinese").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 14) {
                Text(ChineseAstrology.animalEmoji[r.animal]).font(.system(size: 56))
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(ChineseAstrology.animals[r.animal]) di \(element)").font(.title3.weight(.semibold))
                    Text("\(yangYin) · anno \(ChineseAstrology.stemChars[r.yearStem])\(ChineseAstrology.branchChars[r.animal]) (\(ChineseAstrology.stemPinyin[r.yearStem]) \(ChineseAstrology.branchPinyin[r.animal]))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text(ChineseAstrology.traits[r.animal]).font(.subheadline)
            Text(ChineseAstrology.elementText[r.yearStem / 2]).font(.caption).foregroundStyle(.secondary)
            Divider().overlay(Color.white.opacity(0.08))
            LabeledContent("Data lunare", value: "giorno \(r.lunarDay) del mese \(r.lunarMonth)\(r.leapMonth ? " (bisestile)" : "")")
                .font(.subheadline)
            if let ny = r.newYear {
                LabeledContent("Capodanno di quell'anno", value: ny.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "it_IT"))))
                    .font(.subheadline)
            }
        }
        .card()
    }

    private func pillarsCard(_ r: ChineseReading) -> some View {
        let titles = ["Ora", "Giorno", "Mese", "Anno"]
        let boxes = r.pillars
        return VStack(alignment: .leading, spacing: 10) {
            Text("I quattro pilastri (BaZi)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { i in
                    let p = boxes[i].pillar
                    VStack(spacing: 4) {
                        Text(titles[i]).font(.caption2).foregroundStyle(.secondary)
                        Text(p.stemChar).font(.system(size: 30, weight: .medium))
                        Text(p.branchChar).font(.system(size: 30, weight: .medium))
                        Text("\(ChineseAstrology.stemPinyin[p.stem]) \(ChineseAstrology.branchPinyin[p.branch])")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                        Text("\(ChineseAstrology.elements[p.stemElement]) · \(ChineseAstrology.animals[p.branch])")
                            .font(.system(size: 9))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(i == 1 ? Theme.brass.opacity(0.18) : Color.white.opacity(0.05)))
                }
            }
            let d = r.day.pillar
            Text("Il «Maestro del giorno» (evidenziato) è \(ChineseAstrology.stemChars[d.stem]) \(ChineseAstrology.stemPinyin[d.stem]): \(ChineseAstrology.elements[d.stemElement]) \(d.isYang ? "Yang" : "Yin"), considerato il nucleo della persona nella tradizione BaZi.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func elementsCard(_ r: ChineseReading) -> some View {
        let total = max(1, r.elementCount.reduce(0, +))
        return VStack(alignment: .leading, spacing: 8) {
            Text("Equilibrio dei cinque elementi").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(0..<5, id: \.self) { i in
                HStack {
                    Text("\(ChineseAstrology.elementGlyph[i]) \(ChineseAstrology.elements[i])").font(.subheadline).frame(width: 110, alignment: .leading)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule().fill(Theme.brass).frame(width: g.size.width * CGFloat(r.elementCount[i]) / CGFloat(total))
                        }
                    }
                    .frame(height: 8)
                    Text("\(r.elementCount[i])").font(.subheadline.monospacedDigit()).frame(width: 20, alignment: .trailing)
                }
            }
            let missing = (0..<5).filter { r.elementCount[$0] == 0 }.map { ChineseAstrology.elements[$0] }
            Text(missing.isEmpty ? "Tutti e cinque gli elementi sono presenti negli otto caratteri."
                 : "Assenti negli otto caratteri: \(missing.joined(separator: ", ")).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private func affinityCard(_ r: ChineseReading) -> some View {
        let a = r.animal
        let trine = ChineseAstrology.trine(a).filter { $0 != a }
        let friend = ChineseAstrology.secretFriend(a)
        let clash = ChineseAstrology.clash(a)
        func names(_ ids: [Int]) -> String { ids.map { "\(ChineseAstrology.animalEmoji[$0]) \(ChineseAstrology.animals[$0])" }.joined(separator: "  ") }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Affinità e contrasti").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            LabeledContent("Alleati (triade)", value: names(trine)).font(.subheadline)
            LabeledContent("Amico segreto", value: names([friend])).font(.subheadline)
            LabeledContent("In contrasto", value: names([clash])).font(.subheadline)
        }
        .card()
    }
}
