import Foundation

// MARK: - Toponimi lunari

struct MoonFeature: Identifiable {
    enum Kind: String {
        case mare = "Mare / bacino scuro"
        case crater = "Cratere"
        case mountains = "Monti, rupi e valli"
        case landing = "Missione sulla Luna"
    }

    var id: String { name }
    let name: String
    let italian: String
    let kind: Kind
    let lat: Double           // gradi, nord positivo
    let lon: Double           // gradi, est positivo (convenzione IAU)
    let size: Double          // diametro o lunghezza, km
    let note: String

    /// Da quale livello di zoom compare il nome sulla mappa.
    var minZoom: Double {
        switch kind {
        case .landing: return 3
        case .mare: return size >= 300 ? 1 : 2.5
        case .crater: return size >= 150 ? 1.6 : (size >= 80 ? 3 : 5.5)
        case .mountains: return size >= 400 ? 2 : 4.5
        }
    }

    var displayName: String { italian.isEmpty ? name : italian }
}

private func mf(_ name: String, _ italian: String, _ kind: MoonFeature.Kind, _ lat: Double, _ lon: Double,
                _ size: Double, _ note: String = "") -> MoonFeature {
    MoonFeature(name: name, italian: italian, kind: kind, lat: lat, lon: lon, size: size, note: note)
}

enum MoonCatalog {
    static let byName: [String: MoonFeature] = Dictionary(all.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })

    static let all: [MoonFeature] = maria + craters + mountains + missions + extended

    /// Ordine di importanza per disporre i nomi sulla mappa: prima le missioni, poi i rilievi più grandi.
    static let mapOrder: [MoonFeature] = all.sorted { a, b in
        let pa = a.kind == .landing ? 0 : 1, pb = b.kind == .landing ? 0 : 1
        if pa != pb { return pa < pb }
        return a.size > b.size
    }

    /// Altri toponimi IAU, se nel pacchetto c'è il file «moon_names.json»: elenco di
    /// [nome, latitudine, longitudine, diametro_km, tipo] con tipo c (cratere), m (mare), r (monti, rupi, valli).
    private static let extended: [MoonFeature] = {
        guard let url = Bundle.main.url(forResource: "moon_names", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else { return [] }
        var known = Set((maria + craters + mountains + missions).map { $0.name })
        var out: [MoonFeature] = []
        for r in rows where r.count >= 5 {
            guard let name = r[0] as? String, !known.contains(name),
                  let lat = (r[1] as? NSNumber)?.doubleValue, let lon = (r[2] as? NSNumber)?.doubleValue,
                  let size = (r[3] as? NSNumber)?.doubleValue, let t = r[4] as? String else { continue }
            let kind: MoonFeature.Kind = t == "m" ? .mare : (t == "r" ? .mountains : .crater)
            known.insert(name)
            out.append(MoonFeature(name: name, italian: "", kind: kind, lat: lat, lon: lon, size: size, note: ""))
        }
        return out
    }()

    private static let maria: [MoonFeature] = [
        mf("Mare Tranquillitatis", "Mare della Tranquillità", .mare, 8.5, 31.4, 873, "Qui scese l'Apollo 11 nel 1969. Fu chiamato così nel Seicento da Riccioli, che attribuiva ai mari influssi sul clima e sull'animo."),
        mf("Mare Serenitatis", "Mare della Serenità", .mare, 28.0, 17.5, 707, "Bacino circolare quasi perfetto, riempito di basalto; ai suoi bordi atterrò l'Apollo 17."),
        mf("Mare Crisium", "Mare delle Crisi", .mare, 17.0, 59.1, 418, "Il mare isolato a destra, visibile a occhio nudo come una macchia ovale vicino al bordo."),
        mf("Mare Fecunditatis", "Mare della Fecondità", .mare, -7.8, 51.3, 909, "Qui atterrò la sonda sovietica Luna 16, che nel 1970 riportò campioni automaticamente."),
        mf("Mare Nectaris", "Mare del Nettare", .mare, -15.2, 35.5, 333, "Piccolo bacino circolare a sud del Mare della Tranquillità."),
        mf("Mare Imbrium", "Mare delle Piogge", .mare, 32.8, -15.6, 1123, "Il grande bacino da impatto che forma l'«occhio sinistro» della faccia della Luna, formatosi circa 3,9 miliardi di anni fa."),
        mf("Mare Frigoris", "Mare del Freddo", .mare, 56.0, 1.4, 1596, "Lunga fascia scura che corre a nord del Mare delle Piogge."),
        mf("Mare Vaporum", "Mare dei Vapori", .mare, 13.3, 3.6, 245),
        mf("Mare Nubium", "Mare delle Nubi", .mare, -21.3, -16.6, 715, "Nel suo bordo si trova la Rupe Retta."),
        mf("Mare Humorum", "Mare degli Umori", .mare, -24.4, -38.6, 389),
        mf("Mare Cognitum", "Mare Conosciuto", .mare, -10.0, -23.1, 376, "Il nome ricorda le sonde Ranger 7 che nel 1964 vi inviarono le prime immagini ravvicinate."),
        mf("Mare Insularum", "Mare delle Isole", .mare, 7.5, -30.9, 513),
        mf("Mare Undarum", "Mare delle Onde", .mare, 6.8, 68.4, 243),
        mf("Mare Spumans", "Mare Spumeggiante", .mare, 1.1, 65.1, 139),
        mf("Mare Smythii", "Mare di Smyth", .mare, 1.3, 87.5, 373, "Sul bordo orientale: si vede bene solo nei momenti di forte librazione."),
        mf("Mare Marginis", "Mare Marginale", .mare, 13.3, 86.1, 358),
        mf("Mare Humboldtianum", "Mare di Humboldt", .mare, 56.8, 81.5, 273),
        mf("Mare Australe", "Mare Australe", .mare, -38.9, 93.0, 603),
        mf("Mare Anguis", "Mare del Serpente", .mare, 22.6, 67.7, 144),
        mf("Mare Orientale", "Mare Orientale", .mare, -19.4, -92.8, 327, "Magnifico bacino a tre anelli sul bordo occidentale, quasi tutto sulla faccia nascosta: fu fotografato per intero dalle sonde Lunar Orbiter."),
        mf("Oceanus Procellarum", "Oceano delle Tempeste", .mare, 18.4, -57.4, 2568, "La più vasta distesa scura visibile, circa 2500 km."),
        mf("Mare Moscoviense", "Mare di Mosca", .mare, 27.3, 147.9, 277, "Uno dei pochi mari della faccia nascosta."),
        mf("Mare Ingenii", "Mare dell'Ingegno", .mare, -33.7, 163.5, 318),
        mf("Lacus Somniorum", "Lago dei Sogni", .mare, 38.0, 29.2, 384),
        mf("Lacus Mortis", "Lago della Morte", .mare, 45.0, 27.2, 151),
        mf("Lacus Excellentiae", "Lago dell'Eccellenza", .mare, -35.4, -44.0, 184),
        mf("Lacus Timoris", "Lago della Paura", .mare, -38.8, -27.3, 117),
        mf("Lacus Felicitatis", "Lago della Felicità", .mare, 19.0, 5.0, 90),
        mf("Sinus Medii", "Baia di Mezzo", .mare, 2.4, 1.7, 335, "Si trova vicino al centro del disco lunare visto dalla Terra."),
        mf("Sinus Aestuum", "Baia della Calura", .mare, 10.9, -8.8, 290),
        mf("Sinus Iridum", "Baia degli Arcobaleni", .mare, 44.1, -31.7, 236, "Un semicerchio sul bordo settentrionale del Mare delle Piogge, uno dei paesaggi più belli, meglio visibile attorno al primo quarto."),
        mf("Sinus Roris", "Baia della Rugiada", .mare, 54.0, -56.6, 202),
        mf("Sinus Asperitatis", "Baia dell'Asprezza", .mare, -3.8, 27.4, 206),
        mf("Sinus Amoris", "Baia dell'Amore", .mare, 19.9, 38.3, 100),
        mf("Palus Putredinis", "Palude del Marciume", .mare, 26.5, 0.4, 161, "Vicino al sito dell'Apollo 15."),
        mf("Palus Somni", "Palude del Sonno", .mare, 14.1, 45.0, 163),
        mf("Palus Epidemiarum", "Palude delle Epidemie", .mare, -32.0, -28.2, 300)
    ]

    private static let craters: [MoonFeature] = [
        mf("Tycho", "", .crater, -43.3, -11.2, 85, "Giovane cratere (108 milioni di anni) con i raggi più lunghi della Luna, ben visibili al plenilunio. Dedicato a Tycho Brahe."),
        mf("Copernicus", "Copernico", .crater, 9.6, -20.0, 93, "Gioiello del Mare delle Piogge, con terrazze interne e raggi luminosi; profondo 3,8 km."),
        mf("Kepler", "Keplero", .crater, 8.1, -38.0, 32),
        mf("Aristarchus", "Aristarco", .crater, 23.7, -47.4, 40, "Il cratere più luminoso della Luna; talora si sono segnalati bagliori transitori."),
        mf("Plato", "Platone", .crater, 51.6, -9.4, 101, "Largo cratere dal fondo scuro e liscio, ai bordi del Mare del Freddo."),
        mf("Archimedes", "Archimede", .crater, 29.7, -4.0, 83),
        mf("Aristillus", "Aristillo", .crater, 33.9, 1.2, 55),
        mf("Autolycus", "Autolico", .crater, 30.7, 1.5, 39),
        mf("Eratosthenes", "Eratostene", .crater, 14.5, -11.3, 58, "Estremità dei Monti Appennini; dà il nome al periodo geologico Eratosteniano."),
        mf("Ptolemaeus", "Tolomeo", .crater, -9.3, -1.8, 153, "Vasto cratere dal fondo piatto, il primo di una catena di tre."),
        mf("Alphonsus", "Alfonso", .crater, -13.4, -3.2, 119, "Nel 1958 Nikolai Kozyrev vi osservò un presunto fenomeno vulcanico."),
        mf("Arzachel", "Arzachel", .crater, -18.2, -1.9, 97),
        mf("Albategnius", "Albategnio", .crater, -11.2, 4.1, 114),
        mf("Hipparchus", "Ipparco", .crater, -5.5, 5.2, 138),
        mf("Theophilus", "Teofilo", .crater, -11.4, 26.4, 100, "Imponente cratere con picco centrale alto 1,4 km."),
        mf("Cyrillus", "Cirillo", .crater, -13.2, 24.0, 98),
        mf("Catharina", "Caterina", .crater, -18.1, 23.4, 100),
        mf("Posidonius", "Posidonio", .crater, 31.8, 29.9, 95),
        mf("Aristoteles", "Aristotele", .crater, 50.2, 17.4, 87),
        mf("Eudoxus", "Eudosso", .crater, 44.3, 16.3, 67),
        mf("Atlas", "Atlante", .crater, 46.7, 44.4, 87),
        mf("Hercules", "Ercole", .crater, 46.7, 39.1, 69),
        mf("Endymion", "Endimione", .crater, 53.6, 56.4, 123),
        mf("Grimaldi", "Grimaldi", .crater, -5.5, -68.3, 172, "Una delle zone più scure della Luna, vicino al bordo occidentale."),
        mf("Riccioli", "Riccioli", .crater, -3.3, -74.6, 139, "Intitolato a Giovanni Battista Riccioli, che nel 1651 diede i nomi ai mari e a molti crateri."),
        mf("Gassendi", "Gassendi", .crater, -17.6, -40.1, 110),
        mf("Bullialdus", "Bullialdo", .crater, -20.7, -22.2, 61),
        mf("Clavius", "Clavio", .crater, -58.8, -14.4, 231, "Uno dei crateri più grandi della faccia visibile, con una catena di crateri interni."),
        mf("Maginus", "Magino", .crater, -50.5, -6.3, 194),
        mf("Longomontanus", "Longomontano", .crater, -49.6, -21.8, 145),
        mf("Schickard", "Schickard", .crater, -44.0, -55.3, 227),
        mf("Petavius", "Petavio", .crater, -25.1, 60.4, 177, "Cratere con picco centrale e una lunga fenditura (rima) sul fondo."),
        mf("Langrenus", "Langreno", .crater, -8.9, 61.1, 132),
        mf("Vendelinus", "Vendelino", .crater, -16.4, 61.6, 147),
        mf("Furnerius", "Furnerio", .crater, -36.0, 60.4, 125),
        mf("Janssen", "Janssen", .crater, -45.4, 40.3, 190),
        mf("Stöfler", "Stöfler", .crater, -41.1, 6.0, 126),
        mf("Walter", "Walter", .crater, -33.1, 0.9, 140),
        mf("Pitatus", "Pitato", .crater, -29.9, -13.5, 106),
        mf("Lansberg", "Lansberg", .crater, -0.3, -26.6, 38),
        mf("Reinhold", "Reinhold", .crater, 3.3, -22.8, 42),
        mf("Timocharis", "Timocari", .crater, 26.7, -13.1, 34),
        mf("Lambert", "Lambert", .crater, 25.8, -21.0, 30),
        mf("Pytheas", "Pitea", .crater, 20.6, -20.6, 20),
        mf("Delisle", "Delisle", .crater, 25.4, -34.6, 25),
        mf("Herodotus", "Erodoto", .crater, 23.2, -49.7, 35),
        mf("Schiaparelli", "Schiaparelli", .crater, 23.4, -58.8, 24, "Dedicato all'astronomo italiano Giovanni Schiaparelli."),
        mf("Cleomedes", "Cleomede", .crater, 27.7, 55.5, 126),
        mf("Macrobius", "Macrobio", .crater, 21.3, 46.0, 64),
        mf("Proclus", "Proclo", .crater, 16.1, 46.9, 28, "Da qui si dipartono raggi molto luminosi."),
        mf("Taruntius", "Taruntio", .crater, 5.6, 46.5, 56),
        mf("Messier", "Messier", .crater, -1.9, 47.6, 14, "Coppia di crateri allungati che sembrano una «cometa»; dedicati a Charles Messier."),
        mf("Bessel", "Bessel", .crater, 21.8, 17.9, 16),
        mf("Linné", "Linneo", .crater, 27.7, 11.8, 2.2, "Piccolissimo cratere: nel 1866 un osservatore sostenne che fosse cambiato, e la «scomparsa di Linné» divenne un famoso equivoco."),
        mf("Manilius", "Manilio", .crater, 14.5, 9.1, 39),
        mf("Menelaus", "Menelao", .crater, 16.3, 16.0, 27),
        mf("Julius Caesar", "Giulio Cesare", .crater, 9.0, 15.4, 91),
        mf("Fra Mauro", "Fra Mauro", .crater, -6.0, -17.0, 95, "La formazione di Fra Mauro fu meta dell'Apollo 14 (1971)."),
        mf("Descartes", "Cartesio", .crater, -11.7, 15.7, 48, "Zona degli altopiani esplorata dall'Apollo 16."),
        mf("Abulfeda", "Abulfeda", .crater, -13.8, 13.9, 62),
        mf("Rheita", "Rheita", .crater, -37.1, 47.2, 70),
        mf("Mercator", "Mercatore", .crater, -29.3, -26.1, 47),
        mf("Capuanus", "Capuano", .crater, -34.9, -26.7, 60),
        mf("Wilhelm", "Wilhelm", .crater, -43.2, -20.8, 106),
        mf("Orontius", "Orontio", .crater, -40.6, -4.3, 122),
        mf("Hevelius", "Hevelius", .crater, 2.2, -67.6, 115),
        mf("Cavalerius", "Cavalieri", .crater, 5.1, -66.8, 57),
        mf("Billy", "Billy", .crater, -13.8, -50.1, 46),
        mf("Hansteen", "Hansteen", .crater, -11.5, -52.0, 45),
        mf("Euclides", "Euclide", .crater, -7.4, -29.5, 11),
        mf("Sacrobosco", "Sacrobosco", .crater, -23.7, 16.7, 98),
        mf("Maurolycus", "Maurolico", .crater, -42.0, 14.0, 114, "Dedicato a Francesco Maurolico, matematico siciliano."),
        mf("Cassini", "Cassini", .crater, 40.2, 4.6, 57),
        mf("Peirce", "Peirce", .crater, 18.3, 53.5, 19),
        mf("Picard", "Picard", .crater, 14.6, 54.7, 23),
        mf("Pythagoras", "Pitagora", .crater, 63.5, -62.8, 142),
        mf("J. Herschel", "J. Herschel", .crater, 62.0, -42.2, 165),
        mf("Philolaus", "Filolao", .crater, 72.1, -32.4, 70),
        mf("Anaxagoras", "Anassagora", .crater, 73.4, -10.1, 51),
        mf("Gauss", "Gauss", .crater, 35.9, 79.0, 177),
        mf("Humboldt", "Humboldt", .crater, -27.0, 81.0, 207),
        mf("Bailly", "Bailly", .crater, -66.5, -69.1, 303, "Fra i più grandi crateri della faccia visibile, vicino al polo sud."),
        mf("Newton", "Newton", .crater, -76.7, -16.9, 78, "Al suo interno si trovano alcune zone perennemente in ombra."),
        mf("Moretus", "Moreto", .crater, -70.6, -5.5, 111),
        mf("Tsiolkovskiy", "Ciolkovskij", .crater, -20.4, 129.1, 180, "Cratere della faccia nascosta con fondo scuro e picco centrale, dedicato al pioniere dell'astronautica."),
        mf("Hertzsprung", "Hertzsprung", .crater, 1.4, -128.7, 536, "Bacino a due anelli della faccia nascosta."),
        mf("Apollo (bacino)", "Bacino Apollo", .crater, -36.1, -151.8, 492),
        mf("Korolev", "Korolev", .crater, -4.0, -157.4, 437),
        mf("Mendeleev", "Mendeleev", .crater, 5.7, 141.1, 313),
        mf("Compton", "Compton", .crater, 55.9, 104.3, 175),
        mf("Schrödinger", "Schrödinger", .crater, -75.0, 132.4, 312),
        mf("Shackleton", "Shackleton", .crater, -89.9, 0.0, 21, "Sul polo sud: il fondo è in ombra permanente e contiene ghiaccio d'acqua. Intitolato all'esploratore antartico."),
        mf("Cabeus", "Cabeus", .crater, -84.9, -35.5, 98, "Nel 2009 la sonda LCROSS vi si schiantò e rilevò acqua nel materiale sollevato."),
        mf("Faustini", "Faustini", .crater, -87.3, 77.0, 39),
        mf("Bacino Polo Sud–Aitken", "Bacino Polo Sud–Aitken", .crater, -53.0, -169.0, 2500, "Il bacino da impatto più grande e antico della Luna, sulla faccia nascosta, profondo fino a 8 km.")
    ]

    private static let mountains: [MoonFeature] = [
        mf("Montes Apenninus", "Monti Appennini", .mountains, 18.9, -3.7, 600, "La catena più alta, al bordo del Mare delle Piogge: il nome è dovuto alla somiglianza con gli Appennini."),
        mf("Montes Alpes", "Alpi Lunari", .mountains, 46.8, -0.8, 280),
        mf("Vallis Alpes", "Valle delle Alpi", .mountains, 49.0, 3.0, 166, "Una linea retta tagliata nelle Alpi lunari, lunga 166 km."),
        mf("Montes Caucasus", "Monti del Caucaso", .mountains, 38.4, 10.0, 445),
        mf("Montes Carpatus", "Monti Carpazi", .mountains, 14.4, -24.4, 361),
        mf("Montes Pyrenaeus", "Monti Pirenei", .mountains, -9.6, 41.0, 164),
        mf("Montes Haemus", "Monti Emo", .mountains, 17.5, 11.0, 560),
        mf("Montes Taurus", "Monti Tauro", .mountains, 28.0, 41.0, 726),
        mf("Montes Jura", "Monti del Giura", .mountains, 47.0, -34.0, 422, "Incorniciano la Baia degli Arcobaleni."),
        mf("Montes Teneriffe", "Monti Tenerife", .mountains, 47.8, -13.2, 112),
        mf("Montes Recti", "Monti Retti", .mountains, 48.0, -20.1, 90),
        mf("Montes Cordillera", "Monti Cordigliera", .mountains, -17.5, -81.6, 900, "Anello esterno del Mare Orientale."),
        mf("Montes Rook", "Monti Rook", .mountains, -20.6, -83.1, 791),
        mf("Rupes Recta", "Rupe Retta", .mountains, -21.8, -7.8, 110, "La «Muraglia Dritta»: una faglia alta circa 250-300 m, visibile come una linea scura poco prima del primo quarto."),
        mf("Rupes Altai", "Rupe Altai", .mountains, -24.3, 22.6, 427),
        mf("Mons Piton", "Monte Piton", .mountains, 40.8, 0.8, 25),
        mf("Mons Pico", "Monte Pico", .mountains, 45.8, -8.9, 25),
        mf("Mons Hadley", "Monte Hadley", .mountains, 26.5, 4.8, 25, "Il massiccio ai piedi del quale atterrò l'Apollo 15."),
        mf("Mons Rümker", "Monte Rümker", .mountains, 40.8, -58.1, 70, "Altopiano vulcanico nell'Oceano delle Tempeste, destinazione della missione cinese Chang'e 5."),
        mf("Vallis Schröteri", "Valle di Schröter", .mountains, 26.2, -50.8, 168, "La più grande valle sinuosa della Luna, vicino ad Aristarco: un antico canale di lava."),
        mf("Rheita Vallis", "Valle di Rheita", .mountains, -42.5, 51.5, 445)
    ]

    private static let missions: [MoonFeature] = [
        mf("Apollo 11", "Apollo 11 – Base della Tranquillità", .landing, 0.67, 23.47, 0, "20 luglio 1969: Neil Armstrong e Buzz Aldrin compiono i primi passi sulla Luna."),
        mf("Apollo 12", "Apollo 12", .landing, -3.01, -23.42, 0, "Novembre 1969: atterraggio di precisione accanto alla sonda Surveyor 3."),
        mf("Apollo 14", "Apollo 14", .landing, -3.65, -17.47, 0, "Febbraio 1971: sulla formazione di Fra Mauro."),
        mf("Apollo 15", "Apollo 15", .landing, 26.13, 3.63, 0, "Luglio 1971: prima missione con il rover lunare, ai piedi dei Monti Appennini."),
        mf("Apollo 16", "Apollo 16", .landing, -8.97, 15.50, 0, "Aprile 1972: negli altopiani di Descartes."),
        mf("Apollo 17", "Apollo 17", .landing, 20.19, 30.77, 0, "Dicembre 1972: ultima missione umana, nella valle Taurus-Littrow."),
        mf("Luna 9", "Luna 9", .landing, 7.08, -64.37, 0, "1966: prima discesa morbida di una sonda sulla Luna."),
        mf("Luna 16", "Luna 16", .landing, -0.68, 56.30, 0, "1970: prima sonda automatica a riportare campioni."),
        mf("Luna 17 (Lunokhod 1)", "Luna 17 – Lunokhod 1", .landing, 38.28, -35.0, 0, "1970: primo rover telecomandato su un altro corpo celeste."),
        mf("Luna 21 (Lunokhod 2)", "Luna 21 – Lunokhod 2", .landing, 25.85, 30.45, 0, "1973: percorse circa 39 km."),
        mf("Chang'e 3", "Chang'e 3", .landing, 44.12, -19.51, 0, "2013: lander e rover Yutu, la prima discesa morbida dopo 37 anni."),
        mf("Chang'e 4", "Chang'e 4", .landing, -45.46, 177.59, 0, "2019: primo atterraggio sulla faccia nascosta, nel cratere Von Kármán."),
        mf("Chang'e 5", "Chang'e 5", .landing, 43.06, -51.92, 0, "2020: riportò circa 1,7 kg di campioni."),
        mf("Chang'e 6", "Chang'e 6", .landing, -41.64, -153.99, 0, "2024: primi campioni dalla faccia nascosta."),
        mf("Chandrayaan-3", "Chandrayaan-3", .landing, -69.37, 32.32, 0, "2023: la prima missione indiana sulla Luna, vicino al polo sud."),
        mf("SLIM", "SLIM (Giappone)", .landing, -13.3, 25.25, 0, "2024: atterraggio di precisione giapponese."),
        mf("Odysseus (IM-1)", "Odysseus (IM-1)", .landing, -80.13, 1.44, 0, "2024: primo lander commerciale americano sulla Luna, vicino al polo sud."),
        mf("Blue Ghost 1", "Blue Ghost 1", .landing, 18.56, 61.81, 0, "2025: lander commerciale nel Mare delle Crisi.")
    ]
}

// MARK: - Calcolo delle fasi

struct MoonState {
    var elongation: Double      // gradi: 0 luna nuova, 90 primo quarto, 180 piena, 270 ultimo quarto
    var illumination: Double    // 0…1
    var ageDays: Double
    var distanceKm: Double
    var angularDiameter: Double // primi d'arco
    var waxing: Bool { elongation < 180 }

    var name: String {
        let e = elongation
        switch e {
        case ..<22.5, 337.5...: return "Luna nuova"
        case ..<67.5: return "Luna crescente"
        case ..<112.5: return "Primo quarto"
        case ..<157.5: return "Gibbosa crescente"
        case ..<202.5: return "Luna piena"
        case ..<247.5: return "Gibbosa calante"
        case ..<292.5: return "Ultimo quarto"
        default: return "Luna calante"
        }
    }
}

struct PhaseEvent: Identifiable {
    let id: Int
    let name: String
    let date: Date
}

enum MoonMath {
    static let synodicMonth = 29.530588

    private static func eclipticLongitude(ra: Double, dec: Double) -> Double {
        let eps = 23.439 * Astro.rad
        let a = ra * Astro.rad
        let d = dec * Astro.rad
        return Geo.normalized(atan2(sin(a) * cos(eps) + tan(d) * sin(eps), cos(a)) / Astro.rad)
    }

    static func elongation(_ date: Date) -> Double {
        let jd = Astro.julianDate(date)
        let m = Astro.moon(jd)
        let s = Astro.sun(jd)
        return Geo.normalized(eclipticLongitude(ra: m.ra, dec: m.dec) - eclipticLongitude(ra: s.ra, dec: s.dec))
    }

    static func state(_ date: Date) -> MoonState {
        let jd = Astro.julianDate(date)
        let m = Astro.moon(jd)
        let e = elongation(date)
        let illum = (1 - cos(e * Astro.rad)) / 2
        let distance = 6378.14 / sin(m.parallax * Astro.rad)
        let diameter = 2 * atan(1737.4 / distance) / Astro.rad * 60
        return MoonState(elongation: e, illumination: illum, ageDays: e / 360 * synodicMonth,
                         distanceKm: distance, angularDiameter: diameter)
    }

    /// I prossimi quarti e le prossime lune nuove e piene.
    static func upcoming(from start: Date, count: Int = 8) -> [PhaseEvent] {
        let names = ["Luna nuova", "Primo quarto", "Luna piena", "Ultimo quarto"]
        var out: [PhaseEvent] = []
        var t = start
        var prev = Int(elongation(t) / 90) % 4
        let step: TimeInterval = 3600
        let limit = start.addingTimeInterval(86400 * 130)
        while out.count < count && t < limit {
            let n = t.addingTimeInterval(step)
            let q = Int(elongation(n) / 90) % 4
            if q != prev {
                let target = Double(q) * 90
                var lo = t
                var hi = n
                for _ in 0..<24 {
                    let mid = Date(timeIntervalSince1970: (lo.timeIntervalSince1970 + hi.timeIntervalSince1970) / 2)
                    if Geo.wrap180(elongation(mid) - target) < 0 { lo = mid } else { hi = mid }
                }
                out.append(PhaseEvent(id: out.count, name: names[q], date: hi))
                prev = q
            }
            t = n
        }
        return out
    }
}
