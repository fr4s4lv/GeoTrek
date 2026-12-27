import SwiftUI
import CryptoKit

// MARK: - Cache su disco per i contenuti scaricati (foto da Wikipedia e simili)

/// Salva nella cartella Caches ciò che viene scaricato, così le foto già viste restano disponibili senza rete.
enum WebCache {
    private static let dir: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let d = base.appendingPathComponent("GeoTrekWeb", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    private static func file(for url: URL) -> URL {
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
        return dir.appendingPathComponent(hash)
    }

    static func cached(_ url: URL) -> Data? { try? Data(contentsOf: file(for: url)) }

    static func store(_ data: Data, for url: URL) { try? data.write(to: file(for: url), options: .atomic) }

    /// Con `preferCache` usa subito la copia salvata (utile per le immagini); altrimenti prova la rete
    /// e, se non c'è connessione, ricade sulla copia salvata.
    static func fetch(_ request: URLRequest, preferCache: Bool = false) async -> Data? {
        guard let url = request.url else { return nil }
        if preferCache, let d = cached(url) { return d }
        var req = request
        req.timeoutInterval = 15
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return cached(url)
            }
            store(data, for: url)
            return data
        } catch {
            return cached(url)
        }
    }
}

/// Immagine da internet con copia su disco.
struct CachedImage: View {
    let url: URL
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else if failed {
                EmptyView()
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .task(id: url) {
            var req = URLRequest(url: url)
            req.setValue("GeoTrek/1.0 (app personale non commerciale)", forHTTPHeaderField: "User-Agent")
            if let data = await WebCache.fetch(req, preferCache: true), let ui = UIImage(data: data) {
                image = ui
            } else {
                failed = true
            }
        }
    }
}
