import SwiftUI

/// Tavole storiche aggiuntive: Hevelius (Firmamentum Sobiescianum, 1690, colorate) e
/// Alexander Jamieson (A Celestial Atlas, Londra 1822).
enum HistoricPlates {
    /// sigla IAU -> (nome file senza estensione, titolo della tavola)
    static let hevelius: [String: (file: String, title: String)] = [
        "And": ("andromeda", "Andromeda"),
        "Ara": ("pavo_ara_e_triangulum_australe", "Pavo, Ara e Triangulum Australe"),
        "CMa": ("canis_major", "Canis Major"),
        "CMi": ("canis_minor", "Canis Minor"),
        "CVn": ("canes_venatici", "Canes Venatici"),
        "Cam": ("camelo_pardalus", "Camelo Pardalus"),
        "Cap": ("capricornus", "Capricornus"),
        "Cas": ("cassiopeia", "Cassiopeia"),
        "Cen": ("centaurus", "Centaurus"),
        "Cep": ("cepheus", "Cepheus"),
        "Cet": ("cetus", "Cetus"),
        "Cnc": ("cancer", "Cancer"),
        "Col": ("lepus_columba_e_canis_major", "Lepus, Columba e Canis Major"),
        "CrB": ("corona_borealis_e_hercules", "Corona Borealis e Hercules"),
        "Crt": ("hydra_crater_e_corvus", "Hydra, Crater e Corvus"),
        "Crv": ("hydra_crater_e_corvus", "Hydra, Crater e Corvus"),
        "Cyg": ("cygnus", "Cygnus"),
        "Del": ("delphinus_ed_equuleus", "Delphinus ed Equuleus"),
        "Dra": ("draco", "Draco"),
        "Equ": ("delphinus_ed_equuleus", "Delphinus ed Equuleus"),
        "Eri": ("eridanus", "Eridanus"),
        "Gru": ("piscis_notius_e_grus", "Piscis Notius e Grus"),
        "Her": ("hercules", "Hercules"),
        "Hya": ("hydra_crater_e_corvus", "Hydra, Crater e Corvus"),
        "LMi": ("leo_minor", "Leo Minor"),
        "Lac": ("lacerta_sive_stellio", "Lacerta sive Stellio"),
        "Leo": ("leo", "Leo"),
        "Lep": ("lepus_columba_e_canis_major", "Lepus, Columba e Canis Major"),
        "Lib": ("libra", "Libra"),
        "Lup": ("lupus", "Lupus"),
        "Lyn": ("lynx", "Lynx"),
        "Lyr": ("lyra", "Lyra"),
        "Mon": ("monoceros", "Monoceros"),
        "Oph": ("serpens_e_serpentarius", "Serpens e Serpentarius"),
        "Ori": ("orion", "Orion"),
        "Pav": ("pavo_ara_e_triangulum_australe", "Pavo, Ara e Triangulum Australe"),
        "Peg": ("pegasus", "Pegasus"),
        "Per": ("perseus", "Perseus"),
        "PsA": ("piscis_notius_e_grus", "Piscis Notius e Grus"),
        "Sco": ("scorpius", "Scorpius"),
        "Ser": ("serpens_e_serpentarius", "Serpens e Serpentarius"),
        "Sex": ("sextans_uraniae", "Sextans Uraniae"),
        "TrA": ("pavo_ara_e_triangulum_australe", "Pavo, Ara e Triangulum Australe"),
        "Tri": ("triangulum_majus_triangulum_minus_e_musca", "Triangulum Majus, Triangulum Minus e Musca"),
        "UMa": ("ursa_major", "Ursa Major"),
        "UMi": ("ursa_minor", "Ursa Minor")
    ]

    /// sigla IAU -> numero della tavola di Jamieson
    static let jamieson: [String: Int] = [
        "And": 3,
        "Ant": 26,
        "Aps": 28,
        "Aql": 10,
        "Aqr": 21,
        "Ara": 28,
        "Ari": 13,
        "Aur": 4,
        "Boo": 7,
        "CMa": 25,
        "CMi": 25,
        "CVn": 7,
        "Cae": 28,
        "Cam": 4,
        "Cap": 21,
        "Car": 25,
        "Cas": 2,
        "Cen": 19,
        "Cep": 2,
        "Cet": 23,
        "Cha": 28,
        "Cir": 28,
        "Cnc": 16,
        "Col": 24,
        "Com": 7,
        "CrA": 20,
        "CrB": 8,
        "Crt": 27,
        "Cru": 28,
        "Crv": 27,
        "Cyg": 11,
        "Del": 10,
        "Dor": 28,
        "Dra": 2,
        "Equ": 12,
        "Eri": 24,
        "For": 23,
        "Gem": 15,
        "Gru": 28,
        "Her": 8,
        "Hor": 28,
        "Hya": 26,
        "Hyi": 28,
        "Ind": 28,
        "LMi": 5,
        "Lac": 11,
        "Leo": 17,
        "Lep": 24,
        "Lib": 19,
        "Lup": 19,
        "Lyn": 5,
        "Lyr": 11,
        "Men": 28,
        "Mic": 21,
        "Mon": 25,
        "Mus": 28,
        "Nor": 19,
        "Oct": 28,
        "Oph": 9,
        "Ori": 24,
        "Pav": 28,
        "Peg": 12,
        "Per": 3,
        "Phe": 28,
        "Pic": 28,
        "PsA": 21,
        "Psc": 22,
        "Pup": 25,
        "Pyx": 25,
        "Ret": 28,
        "Scl": 23,
        "Sco": 19,
        "Sct": 10,
        "Ser": 9,
        "Sex": 17,
        "Sge": 10,
        "Sgr": 20,
        "Tau": 14,
        "Tel": 28,
        "TrA": 28,
        "Tri": 3,
        "Tuc": 28,
        "UMa": 6,
        "UMi": 2,
        "Vel": 25,
        "Vir": 18,
        "Vol": 28,
        "Vul": 10
    ]

    /// Costellazioni abolite (chiavi di AncientMaps.json) -> tavola di Jamieson
    static let jamiesonAncient: [String: Int] = [
        "Ans": 10,
        "Ant": 10,
        "Argo": 25,
        "Cer": 8,
        "CuM": 2,
        "Fel": 26,
        "GlA": 21,
        "HoF": 3,
        "MaE": 23,
        "Maen": 18,
        "MuB": 13,
        "OfT": 25,
        "Psa": 24,
        "QuM": 7,
        "Ran": 2,
        "Rob": 28,
        "Scp": 24,
        "Sol": 19,
        "TaP": 10,
        "TeH": 4
    ]

    private static var cache: [String: Image] = [:]

    static func image(_ file: String) -> Image? {
        if let img = cache[file] { return img }
        let url = Bundle.main.url(forResource: file, withExtension: "jpg")
            ?? Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art")
        guard let url, let ui = UIImage(contentsOfFile: url.path) else { return nil }
        let img = Image(uiImage: ui)
        cache[file] = img
        return img
    }
}

/// Carte con le tavole storiche, riusabili nelle schede.
struct HistoricPlateCards: View {
    let id: String
    let name: String
    var ancient: Bool = false

    var body: some View {
        VStack(spacing: 14) {
            if !ancient, let h = HistoricPlates.hevelius[id], let img = HistoricPlates.image("hevelius_" + h.file) {
                card(title: "Hevelius, tavola colorata", image: img, zoomTitle: "Hevelius · " + name,
                     note: "Johannes Hevelius, «Firmamentum Sobiescianum» (Danzica, 1690), tavola «\(h.title)». Il cielo è visto dall'esterno, come su un globo: la figura appare speculare rispetto alla volta celeste.")
            }
            if let n = (ancient ? HistoricPlates.jamiesonAncient[id] : HistoricPlates.jamieson[id]),
               let img = HistoricPlates.image("jamieson_\(n)") {
                card(title: "Jamieson, tavola \(n)", image: img, zoomTitle: "Jamieson · tavola \(n)",
                     note: "Alexander Jamieson, «A Celestial Atlas» (Londra, 1822), tavola \(n). La tavola comprende anche le costellazioni vicine; cercare quella di interesse.")
            }
        }
    }

    private func card(title: String, image: Image, zoomTitle: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ZoomableThumbnail(image: image, title: zoomTitle, dark: false)
            Text(note).font(.caption).foregroundStyle(.secondary)
        }
        .card()
    }
}
