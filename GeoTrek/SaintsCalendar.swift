import Foundation

/// Calendario dei santi del giorno e degli onomastici.
///
/// Base: Calendario Romano Generale (rito ordinario) con aggiunte dal Martirologio Romano e dalla
/// tradizione italiana. Il testo è nel formato `MM-GG|principale|altri;altri|nomi extra`:
/// i nomi che iniziano con «*» sono feste o titoli (non persone), quindi non producono onomastici.
/// L'onomastico è ricavato dalla prima parola di ogni nome (prima della virgola); «e» separa più santi.
/// Per sostituire i dati con quelli del Martirologio dell'app Devotio basta rimpiazzare `raw`.
struct SaintDay {
    let month: Int
    let day: Int
    let main: String
    let others: [String]
    let extraNames: [String]
    var grado: String? = nil          // Solennità, Festa, Memoria…
    var vetus: String? = nil          // forma straordinaria (Missale 1962)
    var martyrology: [String] = []    // altri santi del Martirologio Romano
    var onomastici: [String] = []     // nomi dal calendario di Devotio

    /// «Francesco di Sales, vescovo e dottore» → «Francesco di Sales»
    static func title(_ s: String) -> String {
        var t = s.hasPrefix("*") ? String(s.dropFirst()) : s
        if let c = t.firstIndex(of: ",") { t = String(t[..<c]) }
        return t
    }

    /// Descrizione dopo la virgola, se c'è.
    static func note(_ s: String) -> String? {
        guard let c = s.firstIndex(of: ",") else { return nil }
        let n = s[s.index(after: c)...].trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? nil : n
    }

    static func isFeast(_ s: String) -> Bool { s.hasPrefix("*") }

    /// Nomi di battesimo festeggiati in questo giorno.
    var names: [String] {
        if !onomastici.isEmpty {
            var o = onomastici
            for n in extraNames where !o.contains(n) { o.append(n) }
            return o
        }
        var out: [String] = []
        for item in [main] + others where !SaintDay.isFeast(item) {
            let head = SaintDay.title(item)
            for part in head.components(separatedBy: " e ") {
                if let w = part.split(separator: " ").first {
                    let word = String(w)
                    if let f = word.first, f.isUppercase, !out.contains(word) { out.append(word) }
                }
            }
        }
        for n in onomastici + extraNames where !out.contains(n) { out.append(n) }
        return out
    }
}

enum SaintsCalendar {
    // MARK: Dati di Devotio (calendario_santi.json, vite_santi.json)

    private struct DevotioFile: Decodable {
        struct Titolo: Decodable { let titolo: String?; let grado: String? }
        struct Mart: Decodable { let nome: String }
        struct Giorno: Decodable {
            let data: String
            let novus: Titolo?
            let vetus: Titolo?
            let santi: [String]?
            let onomastici: [String]?
            let martirologio: [Mart]?
        }
        let giorni: [Giorno]
    }

    /// Vita di un santo (da Devotio).
    struct Life: Decodable, Identifiable {
        let id: String
        let nome: String
        let data: String?
        let titolo: String?
        let epoca: String?
        let patronati: String?
        let simboli: String?
        let vita: String?
    }

    private static func resource(_ name: String) -> Data? {
        let url = Bundle.main.url(forResource: name, withExtension: "json")
            ?? Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Dati")
        return url.flatMap { try? Data(contentsOf: $0) }
    }

    /// Vite dei santi, per data (MM-GG).
    static let lives: [String: [Life]] = {
        struct Wrap: Decodable { let santi: [Life] }
        guard let data = resource("vite_santi"), let w = try? JSONDecoder().decode(Wrap.self, from: data) else { return [:] }
        return Dictionary(grouping: w.santi.filter { $0.data != nil }, by: { $0.data ?? "" })
    }()

    static func lives(month: Int, day: Int) -> [Life] {
        lives[String(format: "%02d-%02d", month, day)] ?? []
    }

    /// Unisce il calendario interno con quello di Devotio: il giorno principale resta quello curato,
    /// gli altri santi, il Martirologio e gli onomastici vengono da Devotio.
    private static func merged(_ base: [SaintDay]) -> [SaintDay] {
        guard let data = resource("calendario_santi"),
              let file = try? JSONDecoder().decode(DevotioFile.self, from: data) else { return base }
        var byKey: [Int: DevotioFile.Giorno] = [:]
        for g in file.giorni {
            let p = g.data.split(separator: "-")
            if p.count == 2, let m = Int(p[0]), let d = Int(p[1]) { byKey[m * 100 + d] = g }
        }
        return base.map { s in
            guard let g = byKey[s.month * 100 + s.day] else { return s }
            var out = s
            let main = g.novus?.titolo ?? s.main
            out = SaintDay(month: s.month, day: s.day, main: main,
                           others: (g.santi ?? []).filter { !$0.isEmpty },
                           extraNames: s.extraNames)
            out.grado = g.novus?.grado
            out.vetus = g.vetus?.titolo
            let shown = Set(([main] + out.others).map { SaintDay.title($0).lowercased() })
            out.martyrology = (g.martirologio ?? []).map { $0.nome }.filter { !shown.contains(SaintDay.title($0).lowercased()) }
            out.onomastici = g.onomastici ?? []
            return out
        }
    }

    static let all: [SaintDay] = merged(baseList)

    private static let baseList: [SaintDay] = {
        var list: [SaintDay] = []
        for line in raw.split(separator: "\n") {
            let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard f.count >= 2 else { continue }
            let md = f[0].split(separator: "-")
            guard md.count == 2, let m = Int(md[0]), let d = Int(md[1]) else { continue }
            let others = f.count > 2 ? f[2].split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) } : []
            let extra = f.count > 3 ? f[3].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } : []
            list.append(SaintDay(month: m, day: d, main: f[1], others: others.filter { !$0.isEmpty }, extraNames: extra.filter { !$0.isEmpty }))
        }
        return list
    }()

    private static let index: [Int: SaintDay] = {
        var d: [Int: SaintDay] = [:]
        for s in all { d[s.month * 100 + s.day] = s }
        return d
    }()

    static func day(month: Int, day: Int) -> SaintDay? { index[month * 100 + day] }

    /// Date in cui cade l'onomastico per un dato nome (ricerca senza accenti né maiuscole).
    static func search(_ query: String) -> [(SaintDay, String)] {
        let q = query.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        var out: [(SaintDay, String)] = []
        for s in all {
            for item in [s.main] + s.others + s.martyrology where !SaintDay.isFeast(item) {
                let title = SaintDay.title(item)
                let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                if folded.hasPrefix(q) || folded.contains(" " + q) || folded.contains(" e " + q) {
                    out.append((s, title))
                }
            }
            for n in s.onomastici + s.extraNames {
                let folded = n.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                if folded.hasPrefix(q) { out.append((s, n)) }
            }
        }
        return out
    }

    static let raw = """
01-01|*Maria Santissima Madre di Dio|Almachio, martire;Fulgenzio di Ruspe, vescovo|Maria
01-02|Basilio Magno e Gregorio Nazianzeno, vescovi e dottori|Macario di Alessandria, abate
01-03|*Santissimo Nome di Gesù|Genoveffa, vergine;Antero, papa
01-04|Angela da Foligno, religiosa|Elisabetta Anna Seton, religiosa
01-05|Giovanni Nepomuceno Neumann, vescovo|Simeone Stilita, asceta
01-06|*Epifania del Signore|Andrea Bessette, religioso|Gaspare,Melchiorre,Baldassarre,Epifanio
01-07|Raimondo di Peñafort, sacerdote|Luciano di Antiochia, martire
01-08|Severino di Norico, abate
01-09|Adriano di Canterbury, abate|Giuliano e Basilissa, martiri
01-10|Gregorio di Nissa, vescovo|Agatone, papa
01-11|Igino, papa e martire|Teodosio il Cenobiarca, abate
01-12|Tatiana, martire|Aelredo di Rievaulx, abate;Bernardo da Corleone, religioso
01-13|Ilario di Poitiers, vescovo e dottore|Veronica da Binasco, religiosa
01-14|Felice da Nola, sacerdote|Nino di Georgia, vergine
01-15|Mauro, abate|Paolo di Tebe, eremita;Macario il Vecchio, abate
01-16|Marcello I, papa e martire|Berardo e compagni, protomartiri francescani
01-17|Antonio abate|Sulpicio il Pio, vescovo
01-18|Prisca, martire|Margherita d'Ungheria, vergine
01-19|Mario e Marta, martiri|Bassiano di Lodi, vescovo;Canuto IV, re e martire
01-20|Sebastiano, martire|Fabiano, papa e martire;Eutimio il Grande, abate
01-21|Agnese, vergine e martire|Meinrado, eremita
01-22|Vincenzo, diacono e martire|Gaudenzio di Novara, vescovo;Anastasio il Persiano, martire
01-23|Ildefonso di Toledo, vescovo|Emerenziana, vergine e martire;Giovanni l'Elemosiniere, vescovo
01-24|Francesco di Sales, vescovo e dottore|Feliciano di Foligno, vescovo
01-25|*Conversione di san Paolo apostolo||Paolo
01-26|Timoteo e Tito, vescovi|Paola Romana, vedova
01-27|Angela Merici, vergine|Devota, vergine e martire
01-28|Tommaso d'Aquino, sacerdote e dottore|Giulio di Novara, sacerdote
01-29|Costanzo di Perugia, vescovo|Aquilino di Milano, martire;Valerio di Treviri, vescovo
01-30|Martina, vergine e martire|Giacinta Marescotti, religiosa
01-31|Giovanni Bosco, sacerdote|Marcella, vedova
02-01|Brigida d'Irlanda, abbadessa|Verdiana, reclusa;Orso di Aosta, sacerdote
02-02|*Presentazione del Signore|Lorenzo di Canterbury, vescovo
02-03|Biagio, vescovo e martire|Oscar, vescovo (Ansgario)
02-04|Andrea Corsini, vescovo|Veronica, martire;Giuseppe da Leonessa, sacerdote
02-05|Agata, vergine e martire|Avito di Vienne, vescovo
02-06|Paolo Miki e compagni, martiri giapponesi|Dorotea, vergine e martire;Amando, vescovo;Vedasto, vescovo
02-07|Riccardo, re|Egidio Maria di San Giuseppe, religioso
02-08|Girolamo Emiliani, sacerdote|Giuseppina Bakhita, vergine;Giovanni di Matha, sacerdote
02-09|Apollonia, vergine e martire|Sabino di Canosa, vescovo
02-10|Scolastica, vergine|Guglielmo di Maleval, eremita
02-11|*Beata Vergine Maria di Lourdes|Severino di Agaunum, abate|Maria
02-12|Eulalia di Barcellona, vergine e martire|Melezio di Antiochia, vescovo
02-13|Fosca e Maura, martiri|Giordano di Sassonia, religioso
02-14|Cirillo e Metodio, monaci e vescovi, patroni d'Europa|Valentino di Terni, vescovo e martire
02-15|Faustino e Giovita, martiri|Claudio de la Colombière, sacerdote;Sigfrido, vescovo
02-16|Giuliana di Nicomedia, vergine e martire|Onesimo, discepolo di Paolo;Gilberto di Sempringham, sacerdote
02-17|Sette santi fondatori dell'Ordine dei Servi di Maria|Flaviano di Costantinopoli, vescovo|Alessio
02-18|Simeone di Gerusalemme, vescovo e martire|Angelico, religioso e pittore
02-19|Corrado Confalonieri, eremita|Gabino, martire
02-20|Giacinta e Francesco Marto, pastorelli di Fatima|Leone di Catania, vescovo;Eleuterio di Tournai, vescovo
02-21|Pier Damiani, vescovo e dottore|Severiano di Scitopoli, vescovo
02-22|*Cattedra di san Pietro apostolo|Margherita da Cortona, penitente|Pietro
02-23|Policarpo, vescovo e martire
02-24|Etelberto di Kent, re|Modesto di Treviri, vescovo
02-25|Cesario di Nazianzo, medico|Valburga, abbadessa;Tarasio, vescovo
02-26|Alessandro di Alessandria, vescovo|Porfirio di Gaza, vescovo;Nestore, martire
02-27|Gabriele dell'Addolorata, religioso|Leandro di Siviglia, vescovo
02-28|Romano e Lupicino, abati|Ilaro, papa
02-29|Osvaldo di Worcester, vescovo
03-01|Albino di Angers, vescovo|Felice III, papa;Davide di Galles, vescovo
03-02|Agnese di Boemia, badessa|Carlo il Buono, conte delle Fiandre
03-03|Cunegonda, imperatrice|Caterina Drexel, religiosa
03-04|Casimiro, principe di Polonia|Adriano, martire
03-05|Giovanni Giuseppe della Croce, sacerdote|Lucio I, papa
03-06|Coletta, vergine|Fridolino, abate;Marciano, martire
03-07|Perpetua e Felicita, martiri|Teresa Margherita Redi, religiosa
03-08|Giovanni di Dio, religioso|Felice di Dunwich, vescovo;Veremondo, abate
03-09|Francesca Romana, religiosa|Domenico Savio, adolescente;Caterina da Bologna, religiosa
03-10|Simplicio, papa|Quaranta martiri di Sebaste;Giovanni Ogilvie, sacerdote e martire
03-11|Eulogio di Cordova, sacerdote e martire|Sofronio di Gerusalemme, vescovo
03-12|Luigi Orione, sacerdote|Massimiliano di Tebessa, martire;Gregorio Magno (data tradizionale), papa
03-13|Eufrasia, vergine|Cristina di Persia, martire;Rodrigo, martire
03-14|Matilde, regina
03-15|Luisa de Marillac, religiosa|Longino, centurione;Zaccaria, papa;Clemente Maria Hofbauer, sacerdote
03-16|Eriberto, vescovo|Ilario e Taziano, martiri
03-17|Patrizio, vescovo|Gertrude di Nivelles, abbadessa
03-18|Cirillo di Gerusalemme, vescovo e dottore|Salvatore da Horta, religioso;Frediano, vescovo;Edoardo, re e martire
03-19|Giuseppe, sposo della Beata Vergine Maria
03-20|Claudia, martire|Cutberto, vescovo;Martino di Braga, vescovo
03-21|Benedetto da Norcia (transito), abate|Nicola di Flüe, eremita
03-22|Lea, vedova|Benvenuto Scotivoli, vescovo;Deogratias, vescovo
03-23|Turibio di Mongrovejo, vescovo|Giuseppe Oriol, sacerdote
03-24|Oscar Romero, vescovo e martire|Caterina di Svezia, religiosa;Romolo di Genova, vescovo|Gabriele
03-25|*Annunciazione del Signore|Disma, il buon ladrone;Lucia Filippini, religiosa|Maria,Annunziata,Annunziato
03-26|Emanuele, martire|Ludgero, vescovo
03-27|Ruperto di Salisburgo, vescovo|Giovanni l'Eremita
03-28|Sisto III, papa|Castore, vescovo;Gontrano, re
03-29|Bertoldo del Monte Carmelo, religioso|Giona e Barachisio, martiri
03-30|Giovanni Climaco, abate|Amedeo IX di Savoia;Leonardo Murialdo, sacerdote;Quirino, martire
03-31|Beniamino, diacono e martire|Balbina, martire;Guido di Pomposa, abate
04-01|Ugo di Grenoble, vescovo|Valerico, abate
04-02|Francesco da Paola, eremita|Maria Egiziaca, penitente
04-03|Riccardo di Chichester, vescovo|Benedetto il Moro, religioso;Sisto I, papa
04-04|Isidoro di Siviglia, vescovo e dottore
04-05|Vincenzo Ferrer, sacerdote|Irene di Tessalonica, martire
04-06|Celestino I, papa|Guglielmo di Eskilsoe, abate
04-07|Giovanni Battista de La Salle, sacerdote|Egesippo, scrittore;Ermanno Giuseppe, religioso
04-08|Dionigi di Corinto, vescovo|Giulia Billiart, religiosa
04-09|Maria di Cleofa|Valtrude, religiosa;Casilda di Toledo
04-10|Michele de Sanctis, sacerdote|Fulberto di Chartres, vescovo;Terenzio, martire
04-11|Stanislao di Cracovia, vescovo e martire|Gemma Galgani, vergine
04-12|Giulio I, papa|Zeno di Verona, vescovo;Sabba il Goto, martire
04-13|Martino I, papa e martire|Ermenegildo, martire;Margherita da Città di Castello, terziaria
04-14|Valeriano e Tiburzio, martiri|Pietro González (san Telmo), sacerdote
04-15|Anastasia e Basilissa, martiri
04-16|Bernadette Soubirous, vergine|Benedetto Giuseppe Labre, pellegrino;Drogone, eremita
04-17|Aniceto, papa e martire|Roberto di La Chaise-Dieu, abate
04-18|Galdino, vescovo di Milano|Apollonio, senatore e martire
04-19|Leone IX, papa|Espedito, martire
04-20|Agnese di Montepulciano, religiosa|Marcellino di Embrun, vescovo
04-21|Anselmo d'Aosta, vescovo e dottore|Corrado da Parzham, religioso
04-22|Sotero e Caio, papi e martiri|Leonida, martire;Agapito I, papa
04-23|Giorgio, martire|Adalberto di Praga, vescovo e martire
04-24|Fedele da Sigmaringa, sacerdote e martire|Maria Eufrasia Pelletier, religiosa;Mellito, vescovo
04-25|Marco, evangelista|Anniano di Alessandria, vescovo
04-26|Cleto, papa e martire|Marcellino I, papa|Maria
04-27|Zita di Lucca, domestica|Pietro Armengol, religioso
04-28|Pietro Chanel, sacerdote e martire|Luigi Maria Grignion de Montfort, sacerdote;Vitale, martire
04-29|Caterina da Siena, vergine e dottore, patrona d'Italia e d'Europa|Pietro da Verona, martire;Roberto di Molesme, abate;Torpè, martire
04-30|Pio V, papa|Giuseppe Benedetto Cottolengo, sacerdote
05-01|Giuseppe lavoratore|Sigismondo di Borgogna, re;Valpurga, abbadessa;Pellegrino Laziosi, religioso;Geremia, profeta
05-02|Atanasio, vescovo e dottore|Zoe di Roma, martire;Antonino di Firenze, vescovo
05-03|Filippo e Giacomo, apostoli|Alessandro I, papa e martire;Timoteo e Maura, martiri;Giovenale di Narni, vescovo
05-04|Floriano di Lorch, martire|Gottardo di Hildesheim, vescovo;Ciriaco di Gerusalemme, vescovo
05-05|Angelo da Gerusalemme, martire|Nunzio Sulprizio, giovane;Ilario di Arles, vescovo
05-06|Giovanni evangelista ante portam Latinam|Francesco di Laval, vescovo
05-07|Flavia Domitilla, martire|Rosa Venerini, religiosa;Agostino Roscelli, sacerdote;Benedetto II, papa
05-08|Vittore il Moro, martire|Michele arcangelo (apparizione);Pietro di Tarantasia, vescovo;Bonifacio IV, papa
05-09|Pacomio, abate|Isaia, profeta;Gregorio Nazianzeno (data tradizionale), vescovo e dottore
05-10|Giovanni d'Avila, sacerdote e dottore|Damiano de Veuster, sacerdote;Gordiano e Epimaco, martiri
05-11|Ignazio da Laconi, religioso|Mamerto, vescovo;Francesco de Geronimo, sacerdote
05-12|Nereo e Achilleo, martiri|Pancrazio, martire;Leopoldo Mandić, sacerdote;Epifanio di Salamina, vescovo
05-13|*Beata Vergine Maria di Fatima|Maria Domenica Mazzarello, religiosa;Roberto Bellarmino, vescovo (data tradizionale);Servazio, vescovo|Maria
05-14|Mattia, apostolo|Bonifacio di Tarso, martire;Michele Garicoïts, sacerdote
05-15|Isidoro l'agricoltore|Torquato, vescovo;Dimpna, martire;Sofia di Roma, martire;Achille di Larissa, vescovo
05-16|Ubaldo, vescovo di Gubbio|Giovanni Nepomuceno, sacerdote e martire;Simone Stock, religioso;Brendano, abate
05-17|Pasquale Baylon, religioso|Restituta, martire
05-18|Giovanni I, papa e martire|Venanzio di Camerino, martire;Felice da Cantalice, religioso;Erico IX di Svezia, re
05-19|Celestino V, papa|Ivo di Kermartin, sacerdote;Dunstano, vescovo;Urbano I, papa;Pudenziana, vergine
05-20|Bernardino da Siena, sacerdote|Basilla, martire;Colomba di Sens, martire
05-21|Cristoforo Magallanes e compagni, martiri messicani|Eugenio de Mazenod, vescovo
05-22|Rita da Cascia, religiosa|Giulia di Corsica, martire;Quiteria, martire
05-23|Desiderio di Langres, vescovo|Giovanni Battista de' Rossi, sacerdote
05-24|*Beata Vergine Maria Ausiliatrice|Vincenzo di Lérins, monaco;Donaziano e Rogaziano, martiri|Maria,Ausilia,Ausiliatrice
05-25|Beda il Venerabile, sacerdote e dottore|Gregorio VII, papa;Maria Maddalena de' Pazzi, vergine;Maddalena Sofia Barat, religiosa;Dionigi di Milano, vescovo
05-26|Filippo Neri, sacerdote|Eleuterio, papa
05-27|Agostino di Canterbury, vescovo|Melitone di Sardi, vescovo
05-28|Germano di Parigi, vescovo|Margherita Pole, martire;Lanfranco di Canterbury, vescovo
05-29|Sisinnio, Martirio e Alessandro, martiri anauniesi|Massimino di Treviri, vescovo;Bona da Pisa, vergine;Teodosia, martire|Martirio,Alessandro
05-30|Giovanna d'Arco, vergine|Ferdinando III, re;Felice I, papa
05-31|*Visitazione della Beata Vergine Maria|Petronilla, vergine;Fermo e Rustico, martiri;Camilla, vergine|Maria
06-01|Giustino, martire|Annibale Maria Di Francia, sacerdote;Pamfilo, sacerdote e martire
06-02|Marcellino e Pietro, martiri|Erasmo (Elmo), vescovo e martire;Nicola il Pellegrino;Blandina, martire;Eugenio I, papa
06-03|Carlo Lwanga e compagni, martiri ugandesi|Clotilde, regina;Kevin, abate
06-04|Francesco Caracciolo, sacerdote|Quirino di Sescia, vescovo e martire;Metrofane di Bisanzio, vescovo
06-05|Bonifacio, vescovo e martire|Doroteo di Tiro, vescovo
06-06|Norberto, vescovo|Marcellino Champagnat, sacerdote;Filippo, diacono;Claudio di Besançon, vescovo;Ilario di Galeata, abate
06-07|Antonio Maria Gianelli, vescovo|Roberto di Newminster, abate;Paolo I di Costantinopoli, vescovo
06-08|Medardo, vescovo|Guglielmo di York, vescovo;Massimino di Aix, vescovo
06-09|Efrem il Siro, diacono e dottore|Colomba di Iona, abate;Primo e Feliciano, martiri;Anna Maria Taigi, madre di famiglia;Giuseppe Anchieta, sacerdote
06-10|Getulio e compagni, martiri|Landerico, vescovo;Oliva di Anagni, vergine
06-11|Barnaba, apostolo|Paola Frassinetti, religiosa;Felice e Fortunato di Aquileia, martiri
06-12|Onofrio, eremita|Leone III, papa;Giovanni da Sahagún, sacerdote;Basilide e Cirino, martiri;Gaspare Bertoni, sacerdote|Nabore,Nazario
06-13|Antonio di Padova, sacerdote e dottore|Aquilina, martire
06-14|Eliseo, profeta|Metodio di Costantinopoli, patriarca;Valerio e Rufino, martiri
06-15|Vito, martire|Modesto e Crescenzia, martiri;Germana Cousin, pastorella
06-16|Giovanni Francesco Regis, sacerdote|Quirico e Giulitta, martiri;Lutgarda, religiosa;Aureliano di Arles, vescovo
06-17|Raniero di Pisa, eremita|Gregorio Barbarigo, vescovo;Adolfo di Osnabrück, vescovo
06-18|Calogero, eremita|Marco e Marcelliano, martiri;Elisabetta di Schönau, abbadessa;Marina di Bitinia, monaca
06-19|Romualdo, abate|Gervasio e Protasio, martiri;Giuliana Falconieri, vergine;Bruno di Querfurt, vescovo e martire
06-20|Silverio, papa e martire
06-21|Luigi Gonzaga, religioso|Eusebio di Samosata, vescovo;Terenziano di Todi, vescovo
06-22|Paolino di Nola, vescovo|Giovanni Fisher e Tommaso Moro, martiri;Albano, protomartire inglese
06-23|Giuseppe Cafasso, sacerdote|Etelreda, abbadessa;Agrippina, vergine e martire
06-24|*Natività di san Giovanni Battista|Giovanni, il Precursore|Giovanni,Battista
06-25|Guglielmo da Vercelli, abate|Massimo di Torino, vescovo;Febronia, vergine e martire;Eurosia, martire
06-26|Josemaría Escrivá, sacerdote|Giovanni e Paolo, martiri;Vigilio di Trento, vescovo;Davide di Tessalonica, eremita
06-27|Cirillo di Alessandria, vescovo e dottore|Ladislao I d'Ungheria, re;Emma di Gurk, vedova;Zoilo, martire;Sansone, medico
06-28|Ireneo di Lione, vescovo e martire|Paolo I, papa
06-29|Pietro e Paolo, apostoli
06-30|*Primi martiri della Santa Chiesa Romana|Marziale di Limoges, vescovo;Lucina, matrona romana
07-01|Teodorico di Reims, abate|Giulio e Aronne, martiri
07-02|Ottone di Bamberga, vescovo|Bernardino Realino, sacerdote;Processo e Martiniano, martiri
07-03|Tommaso, apostolo|Leone II, papa;Anatolio di Laodicea, vescovo
07-04|Elisabetta di Portogallo, regina|Pier Giorgio Frassati, giovane;Ulrico di Augusta, vescovo;Andrea di Creta, vescovo|Ulderico
07-05|Antonio Maria Zaccaria, sacerdote|Atanasio l'Athonita, abate
07-06|Maria Goretti, vergine e martire|Domenica, martire;Sisoe, eremita;Godeleva, martire
07-07|Pantèno, filosofo|Willibaldo, vescovo;Benedetto XI, papa
07-08|Aquila e Priscilla, discepoli di Paolo|Procopio, martire;Adriano III, papa;Kiliano, vescovo e martire;Eugenio III, papa
07-09|Agostino Zhao Rong e compagni, martiri cinesi|Veronica Giuliani, vergine;Martiri di Gorcum
07-10|Rufina e Seconda, martiri|Amalberga, vedova|Felicita
07-11|Benedetto da Norcia, abate, patrono d'Europa|Pio I, papa;Olga di Kiev, principessa
07-12|Giovanni Gualberto, abate|Nabore e Felice, martiri;Veronica, discepola di Gesù;Ermagora e Fortunato, martiri
07-13|Enrico II, imperatore|Anacleto, papa e martire;Teresa de Los Andes, religiosa;Silas, discepolo di Paolo
07-14|Camillo de Lellis, sacerdote|Kateri Tekakwitha, vergine;Francesco Solano, sacerdote
07-15|Bonaventura, vescovo e dottore|Vladimiro di Kiev, principe;Donaldo, eremita;Giacomo di Nisibi, vescovo;Rosalia di Palermo, eremita
07-16|*Beata Vergine Maria del Monte Carmelo|Eustazio di Antiochia, vescovo;Atenogene, vescovo e martire|Maria,Carmela,Carmelo
07-17|Alessio, mendicante|Marcellina, vergine;Scillitani, martiri;Teresa di Sant'Agostino e compagne, martiri;Leone IV, papa
07-18|Federico di Utrecht, vescovo e martire|Simforosa, martire;Bruno di Segni, vescovo;Materno, vescovo;Arnolfo, vescovo
07-19|Macrina la Giovane, vergine|Simmaco, papa;Arsenio il Grande, eremita;Giusta e Rufina, martiri
07-20|Apollinare di Ravenna, vescovo e martire|Margherita di Antiochia, vergine e martire;Elia, profeta;Aurelio di Cartagine, vescovo
07-21|Lorenzo da Brindisi, sacerdote e dottore|Daniele, profeta;Prassede, vergine;Vittore di Marsiglia, martire
07-22|Maria Maddalena, discepola del Signore|Maddalena
07-23|Brigida di Svezia, religiosa, patrona d'Europa|Liborio, vescovo;Giovanni Cassiano, abate
07-24|Charbel Makhlouf, sacerdote|Cristina di Bolsena, vergine e martire;Boris e Gleb, principi martiri|Cristiana
07-25|Giacomo il Maggiore, apostolo|Cristoforo, martire
07-26|Gioacchino e Anna, genitori della Beata Vergine Maria|Bartolomea Capitanio, vergine
07-27|Pantaleone, medico e martire|Natalia, martire;Sette dormienti di Efeso
07-28|Nazario e Celso, martiri|Vittore I, papa;Innocenzo I, papa;Samsone, vescovo
07-29|Marta e Lazzaro di Betania, amici del Signore|Olaf II di Norvegia, re;Lupo di Troyes, vescovo;Beatrice, martire;Simplicio e Faustino, martiri
07-30|Pietro Crisologo, vescovo e dottore|Abdon e Sennen, martiri;Giulitta, martire
07-31|Ignazio di Loyola, sacerdote|Germano di Auxerre, vescovo;Fabio, martire
08-01|Alfonso Maria de' Liguori, vescovo e dottore|*Pietro in Vincoli;Etelvoldo di Winchester, vescovo
08-02|Eusebio di Vercelli, vescovo|Pier Giuliano Eymard, sacerdote;Stefano I, papa e martire;*Perdono di Assisi
08-03|Lidia di Filippi|Nicodemo, discepolo;Gamaliele, maestro della Legge;Aspreno di Napoli, vescovo
08-04|Giovanni Maria Vianney, sacerdote (Curato d'Ars)|Aristarco, discepolo di Paolo
08-05|*Dedicazione della Basilica di Santa Maria Maggiore|Osvaldo di Northumbria, re e martire;Emidio, vescovo e martire;Nonna, madre di Gregorio Nazianzeno;Cassiano di Autun, martire|Maria
08-06|*Trasfigurazione del Signore|Giusto e Pastore, martiri;Ormisda, papa
08-07|Gaetano da Thiene, sacerdote|Sisto II e compagni, martiri;Donato di Arezzo, vescovo e martire;Alberto da Trapani, religioso
08-08|Domenico di Guzmán, sacerdote|Ciriaco, Largo e Smaragdo, martiri;Maria MacKillop, religiosa
08-09|Teresa Benedetta della Croce (Edith Stein), patrona d'Europa|Romano, martire
08-10|Lorenzo, diacono e martire|Deusdedit di Canterbury, vescovo
08-11|Chiara d'Assisi, vergine|Tiburzio e Susanna, martiri;Filomena, vergine e martire;Equizio, abate
08-12|Giovanna Francesca de Chantal, religiosa|Euplo, diacono e martire;Innocenzo XI, papa
08-13|Ponziano e Ippolito, martiri|Massimo il Confessore, abate;Cassiano di Imola, martire;Radegonda, regina;Giovanni Berchmans, religioso
08-14|Massimiliano Maria Kolbe, sacerdote e martire|Eusebio di Roma, sacerdote;Marcello di Apamea, vescovo
08-15|*Assunzione della Beata Vergine Maria|Tarcisio, martire;Napoleone, martire|Maria,Assunta,Assunto
08-16|Rocco, pellegrino|Stefano d'Ungheria, re;Armello, eremita
08-17|Giacinto di Polonia, sacerdote|Chiara della Croce da Montefalco, religiosa
08-18|Elena, madre di Costantino|Agapito di Palestrina, martire;Alberto Hurtado, sacerdote;Floro e Lauro, martiri
08-19|Giovanni Eudes, sacerdote|Ludovico di Tolosa, vescovo;Sebaldo, eremita;Timoteo, martire
08-20|Bernardo di Chiaravalle, abate e dottore|Samuele, profeta;Filiberto, abate;Leovigildo, martire
08-21|Pio X, papa|Privato, vescovo e martire;Sidonio Apollinare, vescovo
08-22|*Beata Vergine Maria Regina|Timoteo, Ippolito e Sinforiano, martiri;Antonino di Pamiers, martire|Maria,Regina,Ippolito,Sinforiano
08-23|Rosa da Lima, vergine|Filippo Benizi, religioso;Zaccheo, vescovo
08-24|Bartolomeo, apostolo|Audoeno, vescovo;Emilia de Vialar, religiosa
08-25|Ludovico IX, re di Francia|Giuseppe Calasanzio, sacerdote;Patrizia, vergine;Genesio di Arles, martire
08-26|Zeffirino, papa e martire|Alessandro di Bergamo, martire;Teresa di Gesù Jornet, religiosa
08-27|Monica, madre di Agostino|Cesario di Arles, vescovo
08-28|Agostino d'Ippona, vescovo e dottore|Ermete, martire;Giuliano di Brioude, martire
08-29|*Martirio di san Giovanni Battista|Sabina di Roma, martire|Giovanni
08-30|Felice e Adautto, martiri|Margherita Ward, martire;Fiacrio, eremita
08-31|Aristide, filosofo|Raimondo Nonnato, religioso;Paolino di Treviri, vescovo;Giuseppe d'Arimatea;Aidano, vescovo
09-01|Egidio, abate|Verena, eremita;Giosuè, condottiero
09-02|Elpidio, abate|Nonnoso, abate;Giusto di Lione, vescovo
09-03|Gregorio Magno, papa e dottore|Marino, diacono (fondatore di San Marino)
09-04|Rosalia di Palermo, vergine|Rosa da Viterbo, terziaria;Mosè, profeta;Ida di Herzfeld, vedova
09-05|Teresa di Calcutta (Madre Teresa), religiosa|Lorenzo Giustiniani, vescovo;Vittorino di Amiterno, vescovo;Bertino, abate
09-06|Magno di Füssen, abate|Zaccaria, profeta;Eleuterio, abate;Onesiforo, discepolo di Paolo
09-07|Regina, martire|Grato di Aosta, vescovo;Sozonte, martire;Clodoaldo (Cloud), sacerdote
09-08|*Natività della Beata Vergine Maria|Adriano di Nicomedia, martire;Sergio I, papa|Maria,Natività
09-09|Pietro Claver, sacerdote|Gorgonio, martire;Severiano, martire
09-10|Nicola da Tolentino, religioso|Pulcheria, imperatrice;Salvio di Albi, vescovo
09-11|Proto e Giacinto, martiri|Teodora di Alessandria, penitente;Paciano, vescovo;Giovanni Gabriele Perboyre, martire
09-12|*Santissimo Nome di Maria|Guido di Anderlecht, sacrestano;Silvino, vescovo|Maria
09-13|Giovanni Crisostomo, vescovo e dottore|Maurilio, vescovo;Notburga, serva;Amato di Remiremont, abate
09-14|*Esaltazione della Santa Croce|Metodio di Olimpo, vescovo e martire|Croce,Crocifisso
09-15|*Beata Vergine Maria Addolorata|Nicomede, martire;Caterina da Genova, vedova|Maria,Addolorata,Dolores
09-16|Cornelio e Cipriano, martiri|Eufemia, vergine e martire;Ludmilla, duchessa;Edith di Wilton, religiosa;Ninian, vescovo
09-17|Roberto Bellarmino, vescovo e dottore|Ildegarda di Bingen, abbadessa;Satiro, fratello di Ambrogio;Lamberto di Maastricht, vescovo;Francesco Maria da Camporosso, religioso
09-18|Giuseppe da Copertino, sacerdote|Riccardo Pampuri, religioso;Giovanni Macías, religioso
09-19|Gennaro, vescovo e martire|Teodoro di Canterbury, vescovo;Emilia, madre di Basilio
09-20|Andrea Kim Taegon, Paolo Chong Hasang e compagni, martiri coreani|Eustachio, martire;Fausta, martire|Paolo
09-21|Matteo, apostolo ed evangelista|Quadrato, apologista;Giona, profeta
09-22|Maurizio e compagni, martiri|Tommaso da Villanova, vescovo;Ignazio da Santhià, religioso;Salaberga, abbadessa
09-23|Pio da Pietrelcina, sacerdote|Lino, papa e martire;Tecla, vergine e martire;Adamnano, abate
09-24|*Beata Vergine Maria della Mercede|Gerardo di Csanád, vescovo e martire;Pacifico da San Severino, sacerdote|Maria,Mercede,Mercedes
09-25|Cleofa, discepolo|Sergio di Radonez, abate;Firmino di Amiens, vescovo
09-26|Cosma e Damiano, martiri|Cipriano e Giustina, martiri;Paolo VI, papa
09-27|Vincenzo de' Paoli, sacerdote|Fiorenzo, vescovo;Elzeario, nobile;Adolfo e Giovanni, martiri
09-28|Venceslao, martire|Lorenzo Ruiz e compagni, martiri;Eustochio, vergine
09-29|Michele, Gabriele e Raffaele, arcangeli||Gabriele,Raffaele
09-30|Girolamo, sacerdote e dottore|Gregorio l'Illuminatore, vescovo;Sofia, martire;Onorio di Canterbury, vescovo
10-01|Teresa di Gesù Bambino (di Lisieux), vergine e dottore|Remigio, vescovo;Romano il Melode, diacono;Bavone di Gand, eremita
10-02|*Santi Angeli Custodi|Leodegario, vescovo e martire|Angelo,Angela
10-03|Gerardo di Brogne, abate|Dionigi l'Areopagita, vescovo;Candido, martire;Maria Giuseppa Rossello, religiosa
10-04|Francesco d'Assisi, patrono d'Italia|Petronio, vescovo;Aurea di Parigi, abbadessa;Ierotèo, vescovo
10-05|Faustina Kowalska, religiosa|Placido e compagni, martiri;Raimondo da Capua, religioso
10-06|Bruno, sacerdote|Maria Francesca delle Cinque Piaghe, terziaria;Fede d'Agen, martire
10-07|*Beata Vergine Maria del Rosario|Giustina di Padova, martire;Sergio e Bacco, martiri;Marco, papa|Maria,Rosario,Rosaria
10-08|Pelagia di Antiochia, penitente|Reparata, martire;Simeone, profeta
10-09|Dionigi e compagni, martiri|Giovanni Leonardi, sacerdote;Abramo, patriarca;Donnino di Fidenza, martire
10-10|Daniele Comboni, vescovo|Francesco Borgia, religioso;Paolino di York, vescovo;Cerbonio, vescovo
10-11|Giovanni XXIII, papa|Alessandro Sauli, vescovo;Canzio, Canziano e Canzianilla, martiri;Probo, martire
10-12|Serafino da Montegranaro, religioso|Edwin, re e martire;Wilfrido, vescovo
10-13|Edoardo il Confessore, re|Geraldo di Aurillac, nobile;Romolo, martire;Fausto, martire
10-14|Callisto I, papa e martire
10-15|Teresa d'Avila, vergine e dottore|Aurelia, vergine
10-16|Edvige, religiosa|Margherita Maria Alacoque, religiosa;Gerardo Maiella, religioso;Gallo, abate
10-17|Ignazio di Antiochia, vescovo e martire|Contardo Ferrini, giurista;Osea, profeta
10-18|Luca, evangelista
10-19|Paolo della Croce, sacerdote|Giovanni de Brébeuf, Isacco Jogues e compagni, martiri canadesi;Pietro d'Alcantara, religioso;Tommaso da Cori, religioso
10-20|Irene di Portogallo, martire|Maria Bertilla Boscardin, religiosa;Vendelino, eremita
10-21|Orsola e compagne, martiri|Ilarione, abate;Celina di Meaux;Gaspare del Bufalo, sacerdote
10-22|Giovanni Paolo II, papa|Abercio, vescovo;Donato di Fiesole, vescovo;Cordula, martire;Maria Salome
10-23|Giovanni da Capestrano, sacerdote|Giacomo, fratello del Signore;Severino di Colonia, vescovo
10-24|Antonio Maria Claret, vescovo|*Raffaele arcangelo (data tradizionale);Luigi Guanella, sacerdote;Proclo di Costantinopoli, vescovo|Raffaele
10-25|Crispino e Crispiniano, martiri|Tabita, discepola
10-26|Evaristo, papa e martire|Demetrio di Tessalonica, martire;Luciano e Marciano, martiri
10-27|Vincenzo, Sabina e Cristeta, martiri|Elesbaan, re;Capitolina, martire
10-28|Simone e Giuda Taddeo, apostoli|Faro di Meaux, vescovo
10-29|Narciso di Gerusalemme, vescovo|Ermelinda, vergine;Onorato di Vercelli, vescovo
10-30|Marcello di Tangeri, martire|Germano di Capua, vescovo;Gerardo di Potenza, vescovo
10-31|Volfango di Ratisbona, vescovo|Quintino, martire;Alonso Rodríguez, religioso
11-01|*Tutti i Santi|Ercolano di Perugia, vescovo e martire;Benigno di Digione, martire
11-02|*Commemorazione di tutti i fedeli defunti|Giusto di Trieste, martire;Vittorino di Pettau, vescovo e martire
11-03|Martino de Porres, religioso|Malachia di Armagh, vescovo;Silvia, madre di Gregorio Magno;Uberto di Liegi, vescovo
11-04|Carlo Borromeo, vescovo|Vitale e Agricola, martiri;Emerico di Ungheria, principe
11-05|Zaccaria e Elisabetta, genitori di Giovanni Battista|Guido Maria Conforti, vescovo;Berta, abbadessa
11-06|Leonardo di Noblac, eremita|Melanio di Rennes, vescovo
11-07|Ernesto di Zwiefalten, abate|Willibrordo, vescovo;Prosdocimo di Padova, vescovo;Carina, martire;Amaranto, martire;Engelberto di Colonia, vescovo
11-08|Goffredo di Amiens, vescovo|*Quattro Santi Coronati;Deusdedit, papa|Claudio,Nicostrato,Simproniano,Castorio
11-09|*Dedicazione della Basilica Lateranense|Teodoro Tirone, martire;Elisabetta della Trinità, religiosa;Orsino di Bourges, vescovo
11-10|Leone Magno, papa e dottore|Andrea Avellino, sacerdote;Giusto di Canterbury, vescovo
11-11|Martino di Tours, vescovo|Menna, martire;Teodoro Studita, abate;Bartolomeo da Grottaferrata, abate
11-12|Giosafat, vescovo e martire|Giuseppe Moscati, medico;Cuniberto di Colonia, vescovo;Renato, vescovo
11-13|Francesca Saverio Cabrini, religiosa|Stanislao Kostka, religioso;Diego di Alcalá, religioso;Omobono di Cremona, mercante
11-14|Lorenzo O'Toole, vescovo|Giuseppe Pignatelli, religioso;Nicola Tavelić, martire
11-15|Alberto Magno, vescovo e dottore|Leopoldo III d'Austria, margravio;Malo, vescovo
11-16|Margherita di Scozia, regina|Geltrude la Grande, vergine;Edmondo di Abingdon, vescovo;Eucherio di Lione, vescovo
11-17|Elisabetta d'Ungheria, religiosa|Gregorio Taumaturgo, vescovo;Ugo di Lincoln, vescovo
11-18|*Dedicazione delle Basiliche dei Santi Pietro e Paolo apostoli|Rosa Filippina Duchesne, religiosa;Odone di Cluny, abate|Pietro,Paolo
11-19|Matilde di Hackeborn, religiosa|Abdia, profeta;Barlaam, martire;Elisabetta d'Ungheria (data tradizionale), religiosa
11-20|Felice di Valois, religioso|Edmondo, re e martire;Ottavio di Torino, martire
11-21|*Presentazione della Beata Vergine Maria|Gelasio I, papa;Alberto di Lovanio, vescovo e martire|Maria
11-22|Cecilia, vergine e martire|Filemone e Appia, discepoli di Paolo
11-23|Clemente I, papa e martire|Colombano, abate;Felicita di Roma, martire;Lucrezia di Mérida, martire;Miguel Agustín Pro, sacerdote e martire
11-24|Andrea Dung-Lac e compagni, martiri vietnamiti|Flora e Maria, martiri;Crisogono, martire
11-25|Caterina d'Alessandria, vergine e martire|Pietro d'Alessandria, vescovo;Mercurio, martire;Moisè, martire
11-26|Corrado di Costanza, vescovo|Leonardo da Porto Maurizio, sacerdote;Siricio, papa;Silvestro Gozzolini, abate;Delfino di Bordeaux, vescovo
11-27|Virgilio di Salisburgo, vescovo|Massimo di Riez, vescovo;Giacomo l'Interciso, martire;*Beata Vergine Maria della Medaglia Miracolosa
11-28|Giacomo della Marca, sacerdote|Caterina Labouré, religiosa;Gregorio III, papa;Stefano il Giovane, martire;Sostene, discepolo di Paolo
11-29|Saturnino di Tolosa, vescovo e martire
11-30|Andrea, apostolo
12-01|Eligio, vescovo|Carlo de Foucauld, eremita;Ansano, martire;Edmondo Campion, martire
12-02|Bibiana, vergine e martire|Cromazio di Aquileia, vescovo
12-03|Francesco Saverio, sacerdote|Cassiano di Tangeri, martire;Sofonia, profeta;Birino, vescovo
12-04|Barbara, vergine e martire|Giovanni Damasceno, sacerdote e dottore;Giovanni Calabria, sacerdote
12-05|Saba, abate|Crispina, martire
12-06|Nicola di Bari, vescovo|Asella, vergine
12-07|Ambrogio, vescovo e dottore|Giuseppe Maria Tomasi, cardinale;Fara (Burgundofara), abbadessa
12-08|*Immacolata Concezione della Beata Vergine Maria|Eucario, vescovo|Maria,Immacolata,Concetta,Concetto,Immacolato
12-09|Juan Diego Cuauhtlatoatzin|Pietro Fourier, sacerdote;Siro di Pavia, vescovo;Leocadia, martire
12-10|*Beata Vergine Maria di Loreto|Melchiade, papa;Eulalia di Mérida, martire|Maria,Loreta,Loreto
12-11|Damaso I, papa|Daniele lo Stilita, eremita;Barsaba, martire
12-12|*Beata Vergine Maria di Guadalupe|Spiridione di Cipro, vescovo;Epimaco, martire;Corentino, vescovo|Maria,Guadalupe
12-13|Lucia, vergine e martire|Odilia, abbadessa;Eustrazio e compagni, martiri;Aussenzio, martire
12-14|Giovanni della Croce, sacerdote e dottore|Venanzio Fortunato, vescovo;Nicasio, vescovo e martire
12-15|Maria Crocifissa Di Rosa, religiosa|Valeriano, vescovo;Cristiana, vergine
12-16|Adelaide, imperatrice|Albina, martire;Aggeo, profeta
12-17|Lazzaro, amico del Signore|Olimpia, vedova;Daniele, profeta;Sturmio, abate;Begga, vedova
12-18|Graziano di Tours, vescovo|Malachia, profeta;Winebaldo, abate
12-19|Anastasio I, papa|Nemesio, martire;Dario, martire;Urbano V, papa
12-20|Domenico di Silos, abate|Filogonio, vescovo;Zeno, martire
12-21|Pietro Canisio, sacerdote e dottore|Temistocle, martire;Glicerio, martire;Tommaso, apostolo (data tradizionale)
12-22|Flaviano, martire|Demetrio, martire
12-23|Giovanni da Kety, sacerdote|Vittoria, vergine e martire;Anatolia, vergine e martire;Servolo, mendicante;Dagoberto II, re
12-24|Adamo ed Eva, progenitori|Adela, abbadessa
12-25|*Natività del Signore|Anastasia, martire;Eugenia, vergine e martire|Natale,Natalia,Emanuele,Manuel
12-26|Stefano, primo martire|Zosimo, papa;Dionigi, papa
12-27|Giovanni, apostolo ed evangelista|Fabiola, vedova
12-28|*Santi Innocenti, martiri|Antonio di Lérins, abate|Innocenzo,Innocenza
12-29|Tommaso Becket, vescovo e martire|Davide, re e profeta;Trofimo di Arles, vescovo
12-30|Sabino, martire|Anisia, martire
12-31|Silvestro I, papa|Melania la Giovane, religiosa;Colomba di Sens, martire
"""
}
