import SwiftUI

// MARK: - Dati del cielo (catalogo esteso)

struct SkyPoint {
    let ra: Double      // gradi, J2000
    let dec: Double
}

struct SkyStar {
    let ra: Double
    let dec: Double
    let mag: Double
    let bv: Double      // indice di colore B−V (0,6 se ignoto)
}

struct SkyAsterism {
    let name: String
    let priority: Int
    let label: SkyPoint?
    let lines: [[SkyPoint]]
}

struct SkySnapshot {
    var stars: [SkyStar] = []                  // ordinate dalla più luminosa
    var constellationLines: [[SkyPoint]] = []
    var asterisms: [SkyAsterism] = []
    var milkyWay: [[SkyPoint]] = []
    var hip: [Int: SkyPoint] = [:]             // posizione per numero Hipparcos (ancoraggio delle immagini)
    var isEmpty: Bool { stars.isEmpty }
}

/// Dati letti dal renderer: si modificano solo dal thread principale.
enum SkyDataStore {
    static var snapshot = SkySnapshot()
}

// MARK: - Asterismi integrati (funzionano anche senza scaricare nulla)

struct BuiltInAsterism {
    let name: String
    let lines: [[String]]       // id delle stelle in StarCatalog
}

enum BuiltInAsterisms {
    static let all: [BuiltInAsterism] = [
        BuiltInAsterism(name: "Grande Carro", lines: [["merak", "dubhe", "megrez", "phecda", "merak"], ["megrez", "alioth", "mizar", "alkaid"]]),
        BuiltInAsterism(name: "Puntatori", lines: [["merak", "dubhe", "polaris"]]),
        BuiltInAsterism(name: "Triangolo estivo", lines: [["vega", "deneb", "altair", "vega"]]),
        BuiltInAsterism(name: "Triangolo invernale", lines: [["betelgeuse", "sirius", "procyon", "betelgeuse"]]),
        BuiltInAsterism(name: "Esagono invernale", lines: [["sirius", "procyon", "pollux", "capella", "aldebaran", "rigel", "sirius"]]),
        BuiltInAsterism(name: "Grande Quadrato di Pegaso", lines: [["markab", "scheat", "alpheratz", "algenib", "markab"]]),
        BuiltInAsterism(name: "Cintura di Orione", lines: [["alnitak", "alnilam", "mintaka"]]),
        BuiltInAsterism(name: "Croce del Sud", lines: [["gacrux", "acrux"], ["mimosa", "imai"]]),
        BuiltInAsterism(name: "Puntatori del Sud", lines: [["rigilkentaurus", "hadar"]]),
        BuiltInAsterism(name: "Diamante di primavera", lines: [["arcturus", "spica", "denebola", "corcaroli", "arcturus"]]),
        BuiltInAsterism(name: "Falce del Leone", lines: [["rasalas", "adhafera", "algieba", "regulus"]]),
        BuiltInAsterism(name: "Croce del Nord", lines: [["deneb", "sadr", "albireo"]])
    ]
}

// MARK: - Simboli mitologici

enum ConstellationEmblem {
    /// Simbolo associato al personaggio o all'animale della costellazione (sigla IAU).
    static func emoji(_ id: String) -> String? {
        let map: [String: String] = [
            "And": "👸", "Aql": "🦅", "Aqr": "🏺", "Ari": "🐏", "Aur": "🐐", "Boo": "🧑‍🌾", "Cnc": "🦀", "CMa": "🐕",
            "CMi": "🐶", "Cap": "🐐", "Cas": "👑", "Cen": "🏹", "Cep": "🤴", "Cet": "🐋", "Col": "🕊️", "CrB": "👑",
            "Crv": "🐦‍⬛", "Cyg": "🦢", "Del": "🐬", "Dra": "🐉", "Equ": "🐎", "Eri": "🌊", "Gem": "👬", "Her": "💪",
            "Hya": "🐍", "Leo": "🦁", "Lep": "🐇", "Lib": "⚖️", "Lup": "🐺", "Lyr": "🎼", "Oph": "⚕️", "Ori": "🏹",
            "Peg": "🐴", "Per": "⚔️", "Phe": "🔥", "PsA": "🐟", "Psc": "🐟", "Pup": "⛵", "Sge": "🏹", "Sco": "🦂",
            "Sgr": "🏹", "Ser": "🐍", "Tau": "🐂", "Tri": "🔺", "UMa": "🐻", "UMi": "🐻", "Vel": "⛵", "Car": "⛵",
            "Vir": "🌾", "Vul": "🦊", "Cam": "🦒", "CVn": "🐕", "Tuc": "🦜", "Pav": "🦚", "Cha": "🦎", "Tel": "🔭",
            "Mic": "🔬", "Pic": "🎨", "Hor": "🕰️", "Sct": "🛡️", "Crt": "🏆", "CrA": "👑", "Lyn": "🐱", "LMi": "🦁",
            "Mon": "🦄", "Dor": "🐟", "Vol": "🐟", "Cir": "🧭", "Pyx": "🧭", "Ara": "🔥", "Lac": "🦎", "Com": "💇",
            "Gru": "🦩", "Aps": "🐦", "Ind": "🏹", "Mus": "🪰", "Nor": "📐", "Oct": "🧭", "Ret": "🔭", "Scl": "🗿",
            "For": "⚗️", "Sex": "🧭", "TrA": "🔺", "Cae": "🖋️", "Cru": "✝️", "Ant": "💨", "Hyi": "🐍", "Men": "⛰️"
        ]
        return map[id]
    }
}

// MARK: - Download e lettura

@MainActor
final class SkyDataLoader: ObservableObject {
    static let shared = SkyDataLoader()

    @Published private(set) var status: String?
    @Published private(set) var busy = false
    @Published private(set) var version = 0

    private var started = false
    private let bases = ["https://cdn.jsdelivr.net/npm/d3-celestial@0.7.35/data/",
                          "https://raw.githubusercontent.com/ofrohn/d3-celestial/master/data/"]
    private let files = ["stars.6.json", "constellations.lines.json", "asterisms.json", "mw.json"]

    var starCount: Int { SkyDataStore.snapshot.stars.count }

    private var folder: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sky", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func bootstrap() async {
        guard !started else { return }
        started = true
        if hasCache() {
            await reload()
        } else {
            await download()
        }
    }

    private func hasCache() -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent("stars.6.json").path)
    }

    func download() async {
        busy = true
        status = "Scarico il catalogo delle stelle…"
        defer { busy = false }
        var failed: [String] = []
        for name in files {
            var ok = false
            for base in bases where !ok {
                guard let url = URL(string: base + name) else { continue }
                do {
                    let (tmp, response) = try await URLSession.shared.download(from: url)
                    if let http = response as? HTTPURLResponse, http.statusCode != 200 { continue }
                    let dest = folder.appendingPathComponent(name)
                    try? FileManager.default.removeItem(at: dest)
                    try FileManager.default.moveItem(at: tmp, to: dest)
                    ok = true
                } catch {
                    continue
                }
            }
            if !ok { failed.append(name) }
        }
        await reload()
        if failed.contains("stars.6.json") {
            status = "Catalogo non scaricato: serve Internet. Uso intanto le \(StarCatalog.all.count) stelle con nome."
        } else if !failed.isEmpty {
            status = "Alcuni file non sono stati scaricati (\(failed.joined(separator: ", ")))."
        } else {
            status = nil
        }
    }

    func clearCache() {
        for name in files { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
        SkyDataStore.snapshot = SkySnapshot()
        started = false
        version += 1
        status = "Catalogo eliminato."
    }

    private func reload() async {
        let dir = folder
        let snap: SkySnapshot = await Task.detached(priority: .userInitiated) {
            SkyDataParser.load(from: dir)
        }.value
        SkyDataStore.snapshot = snap
        version += 1
    }
}

// MARK: - Lettura dei file GeoJSON

enum SkyDataParser {
    static func load(from dir: URL) -> SkySnapshot {
        var snap = SkySnapshot()
        if let root = json(dir.appendingPathComponent("stars.6.json")) {
            var stars: [SkyStar] = []
            var hipMap: [Int: SkyPoint] = [:]
            for f in features(root) {
                guard let props = f["properties"] as? [String: Any],
                      let mag = number(props["mag"]),
                      let geo = f["geometry"] as? [String: Any],
                      let coords = geo["coordinates"] as? [Any],
                      let p = point(coords) else { continue }
                var bv = 0.6
                if let v = number(props["bv"]) { bv = v }
                else if let t = props["bv"] as? String, let v = Double(t) { bv = v }
                stars.append(SkyStar(ra: p.ra, dec: p.dec, mag: mag, bv: bv))
                if let id = f["id"] as? Int ?? (f["id"] as? NSNumber)?.intValue ?? Int(f["id"] as? String ?? "") {
                    hipMap[id] = p
                }
            }
            snap.hip = hipMap
            stars.sort { $0.mag < $1.mag }
            snap.stars = stars
        }
        if let root = json(dir.appendingPathComponent("constellations.lines.json")) {
            for f in features(root) {
                if let geo = f["geometry"] as? [String: Any] { snap.constellationLines += lines(geo) }
            }
        }
        if let root = json(dir.appendingPathComponent("asterisms.json")) {
            for f in features(root) {
                guard let geo = f["geometry"] as? [String: Any] else { continue }
                let props = f["properties"] as? [String: Any] ?? [:]
                let name = (props["n"] as? String) ?? (f["id"] as? String) ?? ""
                let prio = Int(number(props["p"]) ?? 3)
                var label: SkyPoint?
                if let loc = props["loc"] as? [Any] { label = point(loc) }
                snap.asterisms.append(SkyAsterism(name: name, priority: prio, label: label, lines: lines(geo)))
            }
        }
        if let root = json(dir.appendingPathComponent("mw.json")) {
            for f in features(root) {
                if let geo = f["geometry"] as? [String: Any] { snap.milkyWay += rings(geo) }
            }
        }
        return snap
    }

    private static func json(_ url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func features(_ root: [String: Any]) -> [[String: Any]] {
        (root["features"] as? [[String: Any]]) ?? []
    }

    private static func number(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let n = any as? NSNumber { return n.doubleValue }
        return nil
    }

    private static func point(_ coords: [Any]) -> SkyPoint? {
        guard coords.count >= 2, let lon = number(coords[0]), let lat = number(coords[1]) else { return nil }
        return SkyPoint(ra: lon < 0 ? lon + 360 : lon, dec: lat)
    }

    private static func line(_ any: Any) -> [SkyPoint] {
        guard let arr = any as? [Any] else { return [] }
        return arr.compactMap { ($0 as? [Any]).flatMap(point) }
    }

    private static func lines(_ geo: [String: Any]) -> [[SkyPoint]] {
        guard let type = geo["type"] as? String, let coords = geo["coordinates"] as? [Any] else { return [] }
        switch type {
        case "LineString": return [line(coords)].filter { $0.count > 1 }
        case "MultiLineString": return coords.map(line).filter { $0.count > 1 }
        default: return []
        }
    }

    private static func rings(_ geo: [String: Any]) -> [[SkyPoint]] {
        guard let type = geo["type"] as? String, let coords = geo["coordinates"] as? [Any] else { return [] }
        switch type {
        case "Polygon":
            return coords.map(line).filter { $0.count > 2 }
        case "MultiPolygon":
            var out: [[SkyPoint]] = []
            for poly in coords {
                if let rs = poly as? [Any] { out += rs.map(line).filter { $0.count > 2 } }
            }
            return out
        default: return []
        }
    }
}

// MARK: - Nomi italiani degli asterismi

enum AsterismNames {
    private static let exact: [String: String] = [
        "Big Dipper": "Grande Carro", "Little Dipper": "Piccolo Carro", "Summer Triangle": "Triangolo estivo",
        "Winter Triangle": "Triangolo invernale", "Winter Hexagon": "Esagono invernale", "Winter Circle": "Esagono invernale",
        "Great Square": "Quadrato di Pegaso", "Great Square of Pegasus": "Quadrato di Pegaso", "Pegasus Square": "Quadrato di Pegaso",
        "Orion's Belt": "Cintura di Orione", "Orion's Sword": "Spada di Orione", "Southern Cross": "Croce del Sud",
        "Northern Cross": "Croce del Nord", "False Cross": "Falsa Croce", "Teapot": "Teiera", "Sickle": "Falce del Leone",
        "The Sickle": "Falce del Leone", "Spring Triangle": "Triangolo di primavera", "Autumn Triangle": "Triangolo d'autunno",
        "Pointers": "Puntatori", "Keystone": "Chiave di volta", "Job's Coffin": "Bara di Giobbe", "Water Jar": "Giara d'acqua",
        "Kids": "Capretti", "Milk Dipper": "Cucchiaio del Latte", "Heavenly G": "G celeste", "Diamond of Virgo": "Diamante della Vergine",
        "Great Diamond": "Grande Diamante", "Spring Diamond": "Diamante di primavera", "Coathanger": "Appendiabiti",
        "Arrow": "Freccia", "Circlet": "Cerchietto", "Circlet of Pisces": "Cerchietto dei Pesci", "Head of Hydra": "Testa dell'Idra",
        "Y of Virgo": "Y della Vergine", "Sirius' Companions": "Compagni di Sirio", "Swoosh": "Virgola", "Coffin": "Bara",
        "Poniatowski's Bull": "Toro di Poniatowski", "Frederick's Glory": "Gloria di Federico",
        "Frederick's Glory of the North": "Gloria del Nord di Federico", "Medusa's Head": "Testa di Medusa",
        "Queen's Bow": "Arco della Regina", "The Queen's Bow": "Arco della Regina", "Head of Cepheus": "Testa di Cefeo",
        "Head of Medusa": "Testa di Medusa", "Head of Cetus": "Testa della Balena", "Whale's Head": "Testa della Balena",
        "Cetus Head": "Testa della Balena", "Ursa Major Bowl": "Coppa dell'Orsa Maggiore", "Fish Hook": "Amo",
        "Sagittarius Teapot": "Teiera del Sagittario", "Lion's Sickle": "Falce del Leone", "Great Dog": "Cane Maggiore",
        "Little Dog": "Cane Minore", "Dog Star": "Stella del Cane", "Kite": "Aquilone", "Ladle": "Mestolo", "Handle": "Manico",
        "Bowl": "Coppa", "Spoon": "Cucchiaio", "Sword": "Spada", "Belt": "Cintura", "Bull": "Toro", "Whale": "Balena",
        "Dog": "Cane", "Bow": "Arco", "Head": "Testa", "Square": "Quadrato", "Triangle": "Triangolo", "Diamond": "Diamante",
        "Hyades": "Iadi", "Pleiades": "Pleiadi", "Seven Sisters": "Sette Sorelle", "Beehive": "Alveare", "Beehive Cluster": "Alveare",
        "Little Bear": "Orsa Minore", "Great Bear": "Orsa Maggiore", "Big Bear": "Orsa Maggiore", "Plough": "Aratro", "The Plough": "Aratro",
        "Great Chariot": "Gran Carro", "Charles's Wain": "Carro di Carlo", "Southern Triangle": "Triangolo australe",
        "Northern Triangle": "Triangolo boreale", "Great Triangle": "Grande Triangolo", "Winter Arc": "Arco invernale",
        "Orion's Club": "Clava di Orione", "Orion's Shield": "Scudo di Orione", "Orion's Bow": "Arco di Orione",
        "Hercules' Keystone": "Chiave di volta di Ercole", "Keystone of Hercules": "Chiave di volta di Ercole",
        "Cat's Eyes": "Occhi del Gatto", "Cat's Eye": "Occhio del Gatto", "Eagle's Wings": "Ali dell'Aquila",
        "Southern Pointers": "Puntatori del Sud", "Southern Pointer": "Puntatore del Sud", "Pointer Stars": "Stelle puntatrici",
        "Great Square of Autumn": "Quadrato d'autunno", "Square of Pegasus": "Quadrato di Pegaso", "Dolphin": "Delfino",
        "Job's Coffin ": "Bara di Giobbe", "Sea Goat": "Capra marina", "Lesser Dog": "Cane Minore", "Greater Dog": "Cane Maggiore",
        "Hunter": "Cacciatore", "Archer": "Arciere", "Scorpion's Tail": "Coda dello Scorpione", "Scorpion's Claws": "Chele dello Scorpione",
        "Scorpion's Head": "Testa dello Scorpione", "Scorpion Tail": "Coda dello Scorpione", "Lion's Mane": "Criniera del Leone",
        "Lion's Head": "Testa del Leone", "Bull's Head": "Testa del Toro", "Bull's Horns": "Corna del Toro",
        "Ram's Head": "Testa dell'Ariete", "Twins": "Gemelli", "Crab": "Granchio", "Fishes": "Pesci", "Scales": "Bilancia",
        "Water Carrier": "Acquario", "Goat": "Capra", "Charioteer": "Auriga", "Swan": "Cigno", "Eagle": "Aquila", "Raven": "Corvo",
        "Crow": "Corvo", "Hare": "Lepre", "Centaur": "Centauro", "Serpent": "Serpente", "Snake": "Serpente", "Dragon": "Drago"
    ]

    private static let words: [String: String] = [
        "head": "testa", "circlet": "cerchietto", "square": "quadrato", "triangle": "triangolo", "diamond": "diamante",
        "cross": "croce", "belt": "cintura", "sword": "spada", "sickle": "falce", "coffin": "bara", "jar": "giara",
        "dipper": "carro", "bull": "toro", "whale": "balena", "dog": "cane", "bow": "arco", "swoosh": "virgola",
        "kite": "aquilone", "teapot": "teiera", "ladle": "mestolo", "handle": "manico", "bowl": "coppa", "spoon": "cucchiaio",
        "arrow": "freccia", "glory": "gloria", "great": "grande", "little": "piccolo", "northern": "del nord",
        "southern": "del sud", "summer": "estivo", "winter": "invernale", "spring": "primaverile", "autumn": "autunnale",
        "false": "falsa", "hexagon": "esagono", "circle": "cerchio", "pointers": "puntatori", "milk": "latte",
        "water": "acqua", "telescope": "telescopio", "star": "stella", "stars": "stelle", "the": "", "of": "di",
        "and": "e", "lion": "leone", "fish": "pesce", "hook": "amo", "crown": "corona", "wing": "ala", "wings": "ali",
        "tail": "coda", "neck": "collo", "heart": "cuore", "eye": "occhio", "horn": "corno", "horns": "corna",
        "hand": "mano", "foot": "piede", "knee": "ginocchio", "shield": "scudo", "key": "chiave", "stone": "pietra",
        "chair": "sedia", "throne": "trono", "ship": "nave", "sail": "vela", "net": "rete", "ribbon": "nastro",
        "bear": "orso", "wolf": "lupo", "bird": "uccello", "cup": "coppa", "plough": "aratro", "plow": "aratro",
        "wagon": "carro", "chariot": "cocchio", "lyre": "lira", "harp": "arpa", "cat": "gatto", "mouse": "topo",
        "club": "clava", "keystone": "chiave di volta", "swan": "cigno", "eagle": "aquila", "dolphin": "delfino", "dragon": "drago",
        "serpent": "serpente", "snake": "serpente", "twins": "gemelli", "crab": "granchio", "scorpion": "scorpione",
        "scorpion's": "dello scorpione", "lion's": "del leone", "bull's": "del toro", "ram's": "dell'ariete", "ram": "ariete",
        "goat": "capra", "sea": "mare", "archer": "arciere", "hunter": "cacciatore", "charioteer": "auriga", "bridge": "ponte",
        "claws": "chele", "claw": "chela", "mane": "criniera", "body": "corpo", "back": "dorso", "leg": "gamba", "legs": "gambe",
        "arm": "braccio", "arms": "braccia", "shoulder": "spalla", "shoulders": "spalle", "feet": "piedi",
        "nose": "naso", "mouth": "bocca", "ear": "orecchio", "ears": "orecchie", "beak": "becco", "arc": "arco", "line": "linea",
        "lines": "linee", "pair": "coppia", "twin": "gemello", "sisters": "sorelle", "seven": "sette", "big": "grande",
        "small": "piccolo", "long": "lungo", "short": "corto", "north": "nord", "south": "sud", "east": "est", "west": "ovest",
        "eastern": "orientale", "western": "occidentale", "upper": "superiore", "lower": "inferiore", "left": "sinistro",
        "right": "destro", "red": "rosso", "blue": "blu", "golden": "dorato", "royal": "reale", "queen": "regina", "king": "re",
        "cat's": "del gatto", "eyes": "occhi", "dog's": "del cane", "bear's": "dell'orso", "whale's": "della balena",
        "dipper's": "del carro", "bowl's": "della coppa", "man": "uomo", "woman": "donna", "maiden": "fanciulla",
        "triangles": "triangoli", "squares": "quadrati", "diamonds": "diamanti", "crosses": "croci", "keys": "chiavi",
        "sword's": "della spada", "belt's": "della cintura", "head's": "della testa", "arrowhead": "punta di freccia",
        "w": "W", "y": "Y", "m": "M", "v": "V"
    ]

    private static let people: [String: String] = [
        "Orion": "Orione", "Medusa": "Medusa", "Queen": "della Regina", "King": "del Re", "Hunter": "del Cacciatore",
        "Job": "Giobbe", "Frederick": "Federico", "Poniatowski": "Poniatowski", "Sirius": "Sirio", "Hercules": "Ercole",
        "Perseus": "Perseo", "Andromeda": "Andromeda", "Cassiopeia": "Cassiopea", "Cepheus": "Cefeo", "Venus": "Venere",
        "Neptune": "Nettuno", "Jupiter": "Giove", "Saturn": "Saturno", "Mars": "Marte", "Mercury": "Mercurio"
    ]

    /// Costellazioni con la preposizione già articolata («of Leo» → «del Leone»).
    private static let ofConstellation: [String: String] = [
        "Pisces": "dei Pesci", "Cepheus": "di Cefeo", "Hydra": "dell'Idra", "Leo": "del Leone", "Virgo": "della Vergine",
        "Orion": "di Orione", "Pegasus": "di Pegaso", "Perseus": "di Perseo", "Cygnus": "del Cigno", "Lyra": "della Lira",
        "Scorpius": "dello Scorpione", "Scorpio": "dello Scorpione", "Taurus": "del Toro", "Gemini": "dei Gemelli",
        "Cancer": "del Cancro", "Aquarius": "dell'Acquario", "Andromeda": "di Andromeda", "Cassiopeia": "di Cassiopea",
        "Ursa Major": "dell'Orsa Maggiore", "Ursa Minor": "dell'Orsa Minore", "Bootes": "del Bovaro", "Boötes": "del Bovaro",
        "Hercules": "di Ercole", "Draco": "del Drago", "Aquila": "dell'Aquila", "Sagittarius": "del Sagittario",
        "Capricornus": "del Capricorno", "Capricorn": "del Capricorno", "Libra": "della Bilancia", "Aries": "dell'Ariete",
        "Canis Major": "del Cane Maggiore", "Canis Minor": "del Cane Minore", "Centaurus": "del Centauro",
        "Crux": "della Croce del Sud", "Cetus": "della Balena", "Eridanus": "dell'Eridano", "Lepus": "della Lepre",
        "Auriga": "dell'Auriga", "Ophiuchus": "dell'Ofiuco", "Corvus": "del Corvo", "Delphinus": "del Delfino",
        "Sagitta": "della Freccia", "Corona Borealis": "della Corona Boreale", "Triangulum": "del Triangolo",
        "Lupus": "del Lupo", "Carina": "della Carena", "Vela": "delle Vele", "Puppis": "della Poppa", "Sirius": "di Sirio",
        "Southern Cross": "della Croce del Sud", "the North": "del Nord", "North": "del Nord", "South": "del Sud",
        "the South": "del Sud", "Winter": "d'inverno", "Summer": "d'estate", "Spring": "di primavera", "Autumn": "d'autunno"
    ]

    private static func lowerWords(_ text: String) -> String {
        let parts = text.split(separator: " ").map { w -> String in
            let key = w.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ",.;:"))
            return words[key] ?? String(w)
        }
        let joined = parts.filter { !$0.isEmpty }.joined(separator: " ")
        return joined.prefix(1).uppercased() + joined.dropFirst()
    }

    static func italian(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespaces)
        if let t = exact[name] { return t }
        if name.hasPrefix("The ") { name = String(name.dropFirst(4)); if let t = exact[name] { return t } }
        // «X of Y»
        if let r = name.range(of: " of ") {
            var head = String(name[..<r.lowerBound])
            if head.hasPrefix("The ") { head = String(head.dropFirst(4)) }
            let tail = String(name[r.upperBound...])
            let t = tail.hasPrefix("the ") ? String(tail.dropFirst(4)) : tail
            if let c = ofConstellation[t] ?? ofConstellation[tail] { return lowerWords(head) + " " + c }
            return lowerWords(head) + " di " + lowerWords(t)
        }
        // «A's B»
        if let r = name.range(of: "'s ") {
            let owner = String(name[..<r.lowerBound])
            let thing = String(name[r.upperBound...])
            let o = people[owner] ?? lowerWords(owner)
            return lowerWords(thing) + (o.hasPrefix("del") || o.hasPrefix("della") ? " " : " di ") + o
        }
        return lowerWords(name)
    }
}
