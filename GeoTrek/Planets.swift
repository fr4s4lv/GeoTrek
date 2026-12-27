import Foundation

// MARK: - Pianeti

enum Planet: String, CaseIterable, Identifiable {
    case mercury, venus, earth, mars, jupiter, saturn, uranus, neptune, pluto

    var id: String { rawValue }

    var italian: String {
        switch self {
        case .mercury: return "Mercurio"
        case .venus: return "Venere"
        case .earth: return "Terra"
        case .mars: return "Marte"
        case .jupiter: return "Giove"
        case .saturn: return "Saturno"
        case .uranus: return "Urano"
        case .neptune: return "Nettuno"
        case .pluto: return "Plutone"
        }
    }

    var glyph: String {
        switch self {
        case .mercury: return "☿"
        case .venus: return "♀"
        case .earth: return "⊕"
        case .mars: return "♂"
        case .jupiter: return "♃"
        case .saturn: return "♄"
        case .uranus: return "♅"
        case .neptune: return "♆"
        case .pluto: return "♇"
        }
    }

    var isDwarf: Bool { self == .pluto }

    /// Diametro equatoriale in km.
    var diameterKm: Double {
        switch self {
        case .mercury: return 4879
        case .venus: return 12104
        case .earth: return 12756
        case .mars: return 6792
        case .jupiter: return 142984
        case .saturn: return 120536
        case .uranus: return 51118
        case .neptune: return 49528
        case .pluto: return 2377
        }
    }

    /// Pianeti osservabili dalla Terra (esclusa la Terra).
    static var observable: [Planet] { allCases.filter { $0 != .earth } }
}

struct PlanetPosition {
    var ra: Double              // gradi, alla data
    var dec: Double
    var eclipticLongitude: Double   // gradi, alla data (tropicale)
    var eclipticLatitude: Double
    var distanceAU: Double      // dalla Terra
    var sunDistanceAU: Double   // dal Sole
    var elongation: Double      // gradi, positiva a est del Sole
    var phaseAngle: Double
    var illumination: Double    // 0…1
    var magnitude: Double
    var angularDiameter: Double // secondi d'arco
    var heliocentricLongitude: Double  // gradi, J2000
}

// MARK: - Effemeridi

/// Elementi kepleriani approssimati (E. M. Standish, JPL, validi per gli anni 1800–2050): precisione di qualche primo d'arco.
enum Ephemeris {
    private struct Elements {
        let a: Double, da: Double
        let e: Double, de: Double
        let i: Double, di: Double
        let l: Double, dl: Double
        let w: Double, dw: Double      // longitudine del perielio
        let o: Double, dO: Double      // longitudine del nodo ascendente
    }

    private static func elements(_ p: Planet) -> Elements {
        switch p {
        case .mercury:
            return Elements(a: 0.38709927, da: 0.00000037, e: 0.20563593, de: 0.00001906, i: 7.00497902, di: -0.00594749,
                            l: 252.25032350, dl: 149472.67411175, w: 77.45779628, dw: 0.16047689, o: 48.33076593, dO: -0.12534081)
        case .venus:
            return Elements(a: 0.72333566, da: 0.00000390, e: 0.00677672, de: -0.00004107, i: 3.39467605, di: -0.00078890,
                            l: 181.97909950, dl: 58517.81538729, w: 131.60246718, dw: 0.00268329, o: 76.67984255, dO: -0.27769418)
        case .earth:
            return Elements(a: 1.00000261, da: 0.00000562, e: 0.01671123, de: -0.00004392, i: -0.00001531, di: -0.01294668,
                            l: 100.46457166, dl: 35999.37244981, w: 102.93768193, dw: 0.32327364, o: 0.0, dO: 0.0)
        case .mars:
            return Elements(a: 1.52371034, da: 0.00001847, e: 0.09339410, de: 0.00007882, i: 1.84969142, di: -0.00813131,
                            l: -4.55343205, dl: 19140.30268499, w: -23.94362959, dw: 0.44441088, o: 49.55953891, dO: -0.29257343)
        case .jupiter:
            return Elements(a: 5.20288700, da: -0.00011607, e: 0.04838624, de: -0.00013253, i: 1.30439695, di: -0.00183714,
                            l: 34.39644051, dl: 3034.74612775, w: 14.72847983, dw: 0.21252668, o: 100.47390909, dO: 0.20469106)
        case .saturn:
            return Elements(a: 9.53667594, da: -0.00125060, e: 0.05386179, de: -0.00050991, i: 2.48599187, di: 0.00193609,
                            l: 49.95424423, dl: 1222.49362201, w: 92.59887831, dw: -0.41897216, o: 113.66242448, dO: -0.28867794)
        case .uranus:
            return Elements(a: 19.18916464, da: -0.00196176, e: 0.04725744, de: -0.00004397, i: 0.77263783, di: -0.00242939,
                            l: 313.23810451, dl: 428.48202785, w: 170.95427630, dw: 0.40805281, o: 74.01692503, dO: 0.04240589)
        case .neptune:
            return Elements(a: 30.06992276, da: 0.00026291, e: 0.00859048, de: 0.00005105, i: 1.77004347, di: 0.00035372,
                            l: -55.12002969, dl: 218.45945325, w: 44.96476227, dw: -0.32241464, o: 131.78422574, dO: -0.00508664)
        case .pluto:
            return Elements(a: 39.48211675, da: -0.00031596, e: 0.24882730, de: 0.00005170, i: 17.14001206, di: 0.00004818,
                            l: 238.92903833, dl: 145.20780515, w: 224.06891629, dw: -0.04062942, o: 110.30393684, dO: -0.01183482)
        }
    }

    private static let rad = Double.pi / 180

    /// Coordinate eclittiche eliocentriche (UA) riferite all'equinozio J2000.
    static func heliocentric(_ p: Planet, jd: Double) -> (x: Double, y: Double, z: Double) {
        let t = (jd - 2451545.0) / 36525
        let el = elements(p)
        let a = el.a + el.da * t
        let e = el.e + el.de * t
        let inc = (el.i + el.di * t) * rad
        let l = el.l + el.dl * t
        let w = el.w + el.dw * t
        let o = (el.o + el.dO * t) * rad
        var m = (l - w).truncatingRemainder(dividingBy: 360)
        if m > 180 { m -= 360 }
        if m < -180 { m += 360 }
        let mr = m * rad
        var big = mr + e * sin(mr)
        for _ in 0..<12 {
            let d = (big - e * sin(big) - mr) / (1 - e * cos(big))
            big -= d
            if abs(d) < 1e-10 { break }
        }
        let xp = a * (cos(big) - e)
        let yp = a * sqrt(1 - e * e) * sin(big)
        let om = (w * rad) - o      // argomento del perielio
        let cw = cos(om), sw = sin(om), co = cos(o), so = sin(o), ci = cos(inc), si = sin(inc)
        let x = (cw * co - sw * so * ci) * xp + (-sw * co - cw * so * ci) * yp
        let y = (cw * so + sw * co * ci) * xp + (-sw * so + cw * co * ci) * yp
        let z = (sw * si) * xp + (cw * si) * yp
        return (x, y, z)
    }

    /// Precessione in longitudine dal J2000 alla data, in gradi.
    static func precession(jd: Double) -> Double {
        let t = (jd - 2451545.0) / 36525
        return 1.396971 * t + 0.0003086 * t * t
    }

    static func position(_ p: Planet, jd: Double) -> PlanetPosition {
        let h = heliocentric(p, jd: jd)
        let e = heliocentric(.earth, jd: jd)
        let gx = h.x - e.x, gy = h.y - e.y, gz = h.z - e.z
        let delta = sqrt(gx * gx + gy * gy + gz * gz)
        let r = sqrt(h.x * h.x + h.y * h.y + h.z * h.z)
        let bigR = sqrt(e.x * e.x + e.y * e.y + e.z * e.z)

        let lon2000 = Geo.normalized(atan2(gy, gx) / rad)
        let lat = atan2(gz, hypot(gx, gy)) / rad
        let lonDate = Geo.normalized(lon2000 + precession(jd: jd))

        // equatoriali J2000, poi alla data con la stessa precessione delle stelle
        let eps = 23.43928 * rad
        let xe = gx
        let ye = gy * cos(eps) - gz * sin(eps)
        let ze = gy * sin(eps) + gz * cos(eps)
        let ra2000 = Geo.normalized(atan2(ye, xe) / rad)
        let dec2000 = asin(max(-1, min(1, ze / delta))) / rad
        let now = Astro.starPosition(ra: ra2000, dec: dec2000, jd: jd)

        // Sole visto dalla Terra
        let sunLon = Geo.normalized(atan2(-e.y, -e.x) / rad)
        let cosEl = max(-1, min(1, (bigR * bigR + delta * delta - r * r) / (2 * bigR * delta)))
        let elongationMag = acos(cosEl) / rad
        let sign: Double = Geo.wrap180(lon2000 - sunLon) >= 0 ? 1 : -1
        let cosI = max(-1, min(1, (r * r + delta * delta - bigR * bigR) / (2 * r * delta)))
        let phase = acos(cosI) / rad
        let illum = (1 + cosI) / 2

        let mag = magnitude(p, r: r, delta: delta, phaseAngle: phase)
        let km = delta * 149_597_870.7
        let angular = 2 * atan((p.diameterKm / 2) / km) / rad * 3600

        return PlanetPosition(ra: now.ra, dec: now.dec, eclipticLongitude: lonDate, eclipticLatitude: lat,
                              distanceAU: delta, sunDistanceAU: r, elongation: elongationMag * sign,
                              phaseAngle: phase, illumination: illum, magnitude: mag, angularDiameter: angular,
                              heliocentricLongitude: Geo.normalized(atan2(h.y, h.x) / rad))
    }

    /// Magnitudine visuale approssimata (formule di Meeus). Per Saturno non è incluso l'effetto degli anelli (±1 magnitudine circa).
    static func magnitude(_ p: Planet, r: Double, delta: Double, phaseAngle i: Double) -> Double {
        let d = 5 * log10(r * delta)
        switch p {
        case .mercury: return -0.42 + d + 0.0380 * i - 0.000273 * i * i + 0.000002 * i * i * i
        case .venus: return -4.40 + d + 0.0009 * i + 0.000239 * i * i - 0.00000065 * i * i * i
        case .earth: return 0
        case .mars: return -1.52 + d + 0.016 * i
        case .jupiter: return -9.40 + d + 0.005 * i
        case .saturn: return -8.88 + d
        case .uranus: return -7.19 + d
        case .neptune: return -6.87 + d
        case .pluto: return -1.0 + d
        }
    }
}

// MARK: - Testi e dati

struct PlanetFact {
    let label: String
    let value: String
}

struct PlanetText {
    let tagline: String
    let description: String
    let history: String
    let facts: [PlanetFact]
}

extension Planet {
    var text: PlanetText {
        switch self {
        case .mercury:
            return PlanetText(
                tagline: "Il più piccolo e il più vicino al Sole",
                description: "Mercurio ha una superficie crivellata di crateri, simile a quella della Luna, e un enorme nucleo di ferro. Ha un'atmosfera quasi inesistente, per questo le temperature vanno da circa −180 °C di notte a +430 °C di giorno. La sua rotazione è in risonanza 3:2 con l'orbita: un giorno solare dura 176 giorni terrestri, il doppio del suo anno. Nei crateri polari sempre in ombra si trova ghiaccio d'acqua.",
                history: "Conosciuto fin dall'antichità, fu a lungo scambiato per due astri diversi: una stella del mattino e una della sera. Il nome romano è quello del messaggero degli dèi, per la rapidità con cui compie la sua orbita. La piccola anomalia nel moto del suo perielio, che la gravitazione di Newton non spiegava, fu uno dei primi successi della relatività generale di Einstein (1915). Le sonde Mariner 10 (1974–75) e MESSENGER (in orbita dal 2011 al 2015) lo hanno esplorato; BepiColombo, missione europea e giapponese lanciata nel 2018, è la missione in corso.",
                facts: [
                    PlanetFact(label: "Diametro", value: "4879 km"),
                    PlanetFact(label: "Distanza media dal Sole", value: "0,387 UA (57,9 milioni di km)"),
                    PlanetFact(label: "Anno", value: "87,97 giorni"),
                    PlanetFact(label: "Giorno solare", value: "176 giorni"),
                    PlanetFact(label: "Satelliti", value: "nessuno"),
                    PlanetFact(label: "Gravità in superficie", value: "3,70 m/s² (0,38 g)"),
                    PlanetFact(label: "Temperatura", value: "da −180 a +430 °C")
                ])
        case .venus:
            return PlanetText(
                tagline: "La «gemella» infernale della Terra",
                description: "Venere ha quasi le dimensioni della Terra, ma un'atmosfera di anidride carbonica novanta volte più pesante della nostra, con nubi di acido solforico. L'effetto serra la rende il pianeta più caldo del Sistema solare, con circa 465 °C in superficie. Ruota al contrario (moto retrogrado) in 243 giorni, più del suo anno di 224,7 giorni. È l'astro più luminoso del cielo dopo il Sole e la Luna, fino alla magnitudine −4,9.",
                history: "Nel mondo antico fu «stella del mattino» (Fosforo) e «della sera» (Espero); si dice che Pitagora ne riconoscesse l'identità. Le tavolette babilonesi di Ammisaduqa (circa 1600 a.C.) registrano le sue apparizioni. Nel 1610 Galileo osservò le sue fasi, una prova contro il sistema tolemaico. Fra il 1761 e il 1769 i transiti sul Sole servirono per misurare la distanza Terra–Sole. Nel 1970 la sonda sovietica Venera 7 fu la prima a trasmettere dalla superficie di un altro pianeta; Magellan ne mappò la superficie con il radar nel 1990–94. Il nome è quello della dea romana dell'amore.",
                facts: [
                    PlanetFact(label: "Diametro", value: "12 104 km"),
                    PlanetFact(label: "Distanza media dal Sole", value: "0,723 UA (108,2 milioni di km)"),
                    PlanetFact(label: "Anno", value: "224,7 giorni"),
                    PlanetFact(label: "Rotazione", value: "243 giorni (retrograda)"),
                    PlanetFact(label: "Satelliti", value: "nessuno"),
                    PlanetFact(label: "Gravità in superficie", value: "8,87 m/s² (0,90 g)"),
                    PlanetFact(label: "Temperatura", value: "circa 465 °C")
                ])
        case .earth:
            return PlanetText(
                tagline: "Il nostro pianeta",
                description: "L'unico mondo noto con acqua liquida in superficie, che ne copre circa il 71%, e con la vita. Ha un'atmosfera di azoto e ossigeno, un campo magnetico che la protegge dal vento solare e un grande satellite, la Luna, che stabilizza l'inclinazione dell'asse e provoca le maree.",
                history: "Eratostene di Cirene, attorno al 240 a.C., ne misurò la circonferenza dall'ombra proiettata a Siene e ad Alessandria, con un errore di pochi per cento. Nel 1543 Copernico la collocò in orbita attorno al Sole. Le fotografie «Earthrise» (Apollo 8, 1968) e «Blue Marble» (Apollo 17, 1972) mostrarono per la prima volta la Terra come un globo intero nello spazio. Il suo nome italiano viene dal latino Terra.",
                facts: [
                    PlanetFact(label: "Diametro", value: "12 756 km (equatoriale)"),
                    PlanetFact(label: "Distanza dal Sole", value: "1 UA (149,6 milioni di km)"),
                    PlanetFact(label: "Anno", value: "365,256 giorni"),
                    PlanetFact(label: "Giorno siderale", value: "23 h 56 min"),
                    PlanetFact(label: "Satelliti", value: "1 (la Luna)"),
                    PlanetFact(label: "Gravità in superficie", value: "9,81 m/s²"),
                    PlanetFact(label: "Temperatura media", value: "circa 15 °C")
                ])
        case .mars:
            return PlanetText(
                tagline: "Il pianeta rosso",
                description: "Il colore rosso viene dagli ossidi di ferro della superficie. Marte ha un'atmosfera sottile di anidride carbonica (meno dell'1% della pressione terrestre), calotte polari di ghiaccio, il vulcano più alto del Sistema solare (Olympus Mons, circa 22 km) e un canyon lungo 4000 km, Valles Marineris. Mostra tracce di antica acqua liquida. Ha due piccole lune, Phobos e Deimos. Il giorno dura 24 h 37 min.",
                history: "Gli Egizi lo chiamavano «il Rosso»; i Greci Ares, i Romani Marte, dio della guerra. Dai dati di Tycho Brahe su Marte Keplero ricavò le orbite ellittiche (1609). Nel 1877 Giovanni Schiaparelli vi disegnò dei «canali», parola che fu fraintesa come «canali artificiali» e alimentò la fantasia di una civiltà marziana; nello stesso anno Asaph Hall scoprì Phobos e Deimos. Mariner 4 (1965) ne mandò le prime foto ravvicinate; Viking atterrò nel 1976; i rover Spirit, Opportunity, Curiosity e Perseverance (2021, con il piccolo elicottero Ingenuity) ne hanno esplorato la superficie.",
                facts: [
                    PlanetFact(label: "Diametro", value: "6792 km"),
                    PlanetFact(label: "Distanza media dal Sole", value: "1,524 UA (227,9 milioni di km)"),
                    PlanetFact(label: "Anno", value: "686,98 giorni"),
                    PlanetFact(label: "Giorno", value: "24 h 37 min"),
                    PlanetFact(label: "Satelliti", value: "2 (Phobos e Deimos)"),
                    PlanetFact(label: "Gravità in superficie", value: "3,71 m/s² (0,38 g)"),
                    PlanetFact(label: "Temperatura", value: "da −125 a +20 °C")
                ])
        case .jupiter:
            return PlanetText(
                tagline: "Il gigante del Sistema solare",
                description: "Giove contiene più del doppio della massa di tutti gli altri pianeti messi insieme. È un gigante gassoso di idrogeno ed elio, con bande di nubi e la Grande Macchia Rossa, un anticiclone più grande della Terra osservato da secoli. Ruota rapidissimo: il giorno dura meno di 10 ore. Ha un potente campo magnetico, anelli sottili e oltre 90 lune note, tra cui le quattro grandi scoperte da Galileo: Io, Europa, Ganimede (la luna più grande del Sistema solare) e Callisto.",
                history: "I Babilonesi lo associavano a Marduk, i Greci a Zeus, i Romani a Giove. Il 7 gennaio 1610 Galileo scoprì le quattro lune maggiori: la prova che non tutto gira attorno alla Terra. Nel 1676 Ole Rømer usò i ritardi delle eclissi di Io per dimostrare che la luce ha velocità finita. Le sonde Pioneer 10 (1973) e Voyager (1979) lo visitarono; Galileo (1995–2003) e Juno (dal 2016) ne studiarono l'interno e l'atmosfera, e la missione europea Juice, lanciata nel 2023, è diretta verso le sue lune ghiacciate.",
                facts: [
                    PlanetFact(label: "Diametro", value: "142 984 km (equatoriale)"),
                    PlanetFact(label: "Distanza media dal Sole", value: "5,20 UA (778 milioni di km)"),
                    PlanetFact(label: "Anno", value: "11,86 anni"),
                    PlanetFact(label: "Giorno", value: "9 h 56 min"),
                    PlanetFact(label: "Satelliti", value: "oltre 90"),
                    PlanetFact(label: "Gravità alla sommità delle nubi", value: "24,8 m/s² (2,5 g)"),
                    PlanetFact(label: "Temperatura alla sommità delle nubi", value: "circa −110 °C")
                ])
        case .saturn:
            return PlanetText(
                tagline: "Il signore degli anelli",
                description: "Saturno è famoso per i suoi anelli, fatti di ghiaccio d'acqua e larghi centinaia di migliaia di chilometri ma spessi spesso solo poche decine di metri. È un gigante gassoso così poco denso (0,69 g/cm³) che galleggerebbe nell'acqua. Ruota in circa 10 h 33 min ed è visibilmente schiacciato ai poli. Ha più di 270 lune note: Titano ha un'atmosfera densa e laghi di metano, Encelado emette getti d'acqua da un oceano sotterraneo.",
                history: "Era il pianeta più lontano noto agli antichi: i Greci lo dedicarono a Crono, i Romani a Saturno, dio dell'agricoltura (da cui i Saturnali). Nel 1610 Galileo vide due «orecchie» che non capì; nel 1655 Christiaan Huygens riconobbe l'anello e scoprì Titano. Nel 1675 Giovanni Domenico Cassini individuò la divisione fra gli anelli; nel 1859 James Clerk Maxwell dimostrò che sono fatti di particelle separate. Voyager 1 e 2 lo sorvolarono nel 1980–81; la missione Cassini–Huygens ha esplorato il sistema dal 2004 al 2017, e la sonda Huygens atterrò su Titano il 14 gennaio 2005.",
                facts: [
                    PlanetFact(label: "Diametro", value: "120 536 km (equatoriale)"),
                    PlanetFact(label: "Distanza media dal Sole", value: "9,54 UA (1,43 miliardi di km)"),
                    PlanetFact(label: "Anno", value: "29,46 anni"),
                    PlanetFact(label: "Giorno", value: "10 h 33 min"),
                    PlanetFact(label: "Satelliti", value: "oltre 270"),
                    PlanetFact(label: "Gravità alla sommità delle nubi", value: "10,4 m/s² (1,06 g)"),
                    PlanetFact(label: "Temperatura alla sommità delle nubi", value: "circa −140 °C")
                ])
        case .uranus:
            return PlanetText(
                tagline: "Il gigante di ghiaccio «sdraiato»",
                description: "Urano ruota con l'asse inclinato di 98°: gira praticamente sul fianco, probabilmente per un'antica collisione. Per questo ha stagioni estreme, ciascuna lunga circa 21 anni. Il colore verde-azzurro è dovuto al metano. È un gigante di ghiaccio, con acqua, ammoniaca e metano sotto una spessa atmosfera di idrogeno ed elio, e ha una decina di anelli scuri e circa trenta lune. A occhio nudo è appena percepibile (magnitudine 5,7) in cielo buio.",
                history: "Fu scoperto il 13 marzo 1781 da William Herschel dal giardino di casa a Bath: pensava a una cometa, ma la sua orbita quasi circolare mostrò che era un nuovo pianeta, il primo scoperto con il telescopio. Herschel voleva chiamarlo «Georgium Sidus» in onore di re Giorgio III; Johann Bode propose Urano, il dio greco del cielo, nome adottato universalmente a metà Ottocento. Gli anelli furono scoperti nel 1977; Voyager 2, nel 1986, è l'unica sonda che l'ha visitato.",
                facts: [
                    PlanetFact(label: "Diametro", value: "51 118 km (equatoriale)"),
                    PlanetFact(label: "Distanza media dal Sole", value: "19,19 UA (2,87 miliardi di km)"),
                    PlanetFact(label: "Anno", value: "84,0 anni"),
                    PlanetFact(label: "Giorno", value: "17 h 14 min (retrogrado)"),
                    PlanetFact(label: "Inclinazione dell'asse", value: "97,8°"),
                    PlanetFact(label: "Satelliti", value: "circa trenta"),
                    PlanetFact(label: "Temperatura", value: "circa −195 °C")
                ])
        case .neptune:
            return PlanetText(
                tagline: "Il blu più lontano",
                description: "Nettuno è un gigante di ghiaccio di colore blu intenso, con i venti più veloci del Sistema solare (oltre 2000 km/h) e un calore interno che alimenta tempeste come la Grande Macchia Scura, vista nel 1989 e poi scomparsa. La sua luna maggiore, Tritone, ruota al contrario ed è con ogni probabilità un oggetto della fascia di Kuiper catturato. Invisibile a occhio nudo, richiede un telescopio.",
                history: "È il primo pianeta trovato con il calcolo prima che con il telescopio: dalle irregolarità nel moto di Urano, Urbain Le Verrier (e, indipendentemente, John Couch Adams) predisse la sua posizione. Il 23 settembre 1846 Johann Galle e Heinrich d'Arrest, a Berlino, lo videro a meno di un grado dal punto indicato. Il nome è quello del dio romano del mare. Voyager 2 lo sorvolò il 25 agosto 1989, ed è l'unica sonda ad averlo visitato.",
                facts: [
                    PlanetFact(label: "Diametro", value: "49 528 km (equatoriale)"),
                    PlanetFact(label: "Distanza media dal Sole", value: "30,07 UA (4,50 miliardi di km)"),
                    PlanetFact(label: "Anno", value: "164,8 anni"),
                    PlanetFact(label: "Giorno", value: "16 h 6 min"),
                    PlanetFact(label: "Satelliti", value: "circa 16"),
                    PlanetFact(label: "Temperatura", value: "circa −200 °C")
                ])
        case .pluto:
            return PlanetText(
                tagline: "Il pianeta nano della fascia di Kuiper",
                description: "Plutone è un piccolo mondo di roccia e ghiaccio, più piccolo della nostra Luna, con ghiacciai di azoto, montagne di ghiaccio d'acqua e una sottile atmosfera. La sua orbita è molto ellittica e inclinata di 17°: dal 1979 al 1999 è stato più vicino al Sole di Nettuno. La sua grande luna Caronte è così massiccia che i due corpi ruotano attorno a un punto fra loro, un sistema quasi doppio. Ha in tutto cinque lune.",
                history: "Fu scoperto il 18 febbraio 1930 da Clyde Tombaugh all'Osservatorio Lowell, confrontando lastre fotografiche. Il nome fu proposto da Venetia Burney, una bambina di undici anni di Oxford. Fu considerato il nono pianeta fino al 24 agosto 2006, quando l'Unione Astronomica Internazionale, a Praga, lo riclassificò come pianeta nano. La sonda New Horizons lo sorvolò il 14 luglio 2015, rivelando la grande pianura a forma di cuore chiamata Tombaugh Regio.",
                facts: [
                    PlanetFact(label: "Diametro", value: "2377 km"),
                    PlanetFact(label: "Distanza media dal Sole", value: "39,5 UA (5,9 miliardi di km)"),
                    PlanetFact(label: "Anno", value: "247,9 anni"),
                    PlanetFact(label: "Giorno", value: "6,39 giorni (retrogrado)"),
                    PlanetFact(label: "Satelliti", value: "5 (Caronte, Stige, Notte, Cerbero, Idra)"),
                    PlanetFact(label: "Temperatura", value: "circa −230 °C")
                ])
        }
    }
}
