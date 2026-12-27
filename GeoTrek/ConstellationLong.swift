import SwiftUI

/// Oggetto notevole di una costellazione, con eventuale pagina di Wikipedia per la foto.
struct LongObject: Identifiable {
    let id = UUID()
    let name: String        // es. "M31 · Galassia di Andromeda"
    let kind: String        // es. "Galassia spirale"
    let text: String
    let wiki: String        // titolo della voce su it.wikipedia.org ("" = nessuna foto)
}

func lo(_ name: String, _ kind: String, _ text: String, _ wiki: String = "") -> LongObject {
    LongObject(name: name, kind: kind, text: text, wiki: wiki)
}

/// Schede lunghe: mito (varianti e fonti), storia culturale, letteratura e arte, astronomia, oggetti.
struct ConstellationLong {
    let myth: String
    let history: String
    let lit: String
    let science: String
    let objects: [LongObject]
}

func lg(myth: String, history: String, lit: String, science: String, objects: [LongObject]) -> ConstellationLong {
    ConstellationLong(myth: myth, history: history, lit: lit, science: science, objects: objects)
}

enum ConstellationLongData {
    static let all: [String: ConstellationLong] = {
        var d: [String: ConstellationLong] = [:]
        for part in [partA, partB, partC, partD, partE, partF, partG, partH, partI, partJ, partK] {
            d.merge(part) { first, _ in first }
        }
        return d
    }()
}

/// Foto di un oggetto, caricata da Wikipedia (it) al momento: nessuna immagine di terzi è inclusa nell'app.
struct WikiPhoto: Decodable {
    struct Img: Decodable { let source: String }
    struct Urls: Decodable { struct Page: Decodable { let page: String }; let desktop: Page }
    let type: String?
    let thumbnail: Img?
    let originalimage: Img?
    let content_urls: Urls?
}

struct ObjectPhotoView: View {
    let wiki: String
    @State private var photo: WikiPhoto?
    @State private var failed = false

    var body: some View {
        Group {
            if let p = photo, let s = (p.thumbnail?.source ?? p.originalimage?.source), let url = URL(string: s) {
                VStack(alignment: .leading, spacing: 4) {
                    CachedImage(url: url)
                        .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    if let page = p.content_urls?.desktop.page, let pu = URL(string: page) {
                        Link("Foto da Wikipedia / Wikimedia Commons · autore e licenza nella pagina", destination: pu)
                            .font(.caption2)
                    }
                }
            } else if failed {
                EmptyView()
            } else {
                Color.clear.frame(height: 1)
            }
        }
        .task(id: wiki) { await load() }
    }

    private func load() async {
        guard !wiki.isEmpty,
              let t = wiki.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://it.wikipedia.org/api/rest_v1/page/summary/" + t) else { return }
        do {
            var req = URLRequest(url: url)
            req.setValue("GeoTrek/1.0 (app personale non commerciale)", forHTTPHeaderField: "User-Agent")
            guard let data = await WebCache.fetch(req) else { failed = true; return }
            let decoded = try JSONDecoder().decode(WikiPhoto.self, from: data)
            // pagine di disambiguazione o non standard: nessuna foto (spesso mostrano immagini estranee)
            if let t = decoded.type, t != "standard" { failed = true; return }
            photo = decoded
        } catch {
            failed = true
        }
    }
}
