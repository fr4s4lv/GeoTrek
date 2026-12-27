import UIKit

// MARK: - Sorgente dei tasselli (NASA Moon Trek, mosaico LRO WAC)

/// Mosaico globale della sonda LRO (Wide Angle Camera) a 303 pixel per grado, circa 100 metri per pixel.
/// I tasselli sono quadrati, a coppie di livelli: al livello z ci sono 2^(z+1) colonne e 2^z righe.
/// Immagini di pubblico dominio (NASA/GSFC/Arizona State University).
enum MoonTileSource {
    /// Livello massimo richiesto. Se il server non ha il livello, si usa quello inferiore ingrandito.
    static var maxZoom = 8

    static func url(z: Int, x: Int, y: Int) -> URL {
        URL(string: "https://trek.nasa.gov/tiles/Moon/EQ/LRO_WAC_Mosaic_Global_303ppd_v02/1.0.0/default/default028mm/\(z)/\(y)/\(x).jpg")!
    }

    static func cols(_ z: Int) -> Int { 1 << (z + 1) }
    static func rows(_ z: Int) -> Int { 1 << z }
}

// MARK: - Archivio dei tasselli (memoria + disco)

final class MoonTileCache {
    static let shared = MoonTileCache()

    private let memory = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let io = DispatchQueue(label: "geotrek.moon.tiles", qos: .userInitiated, attributes: .concurrent)
    private let folder: URL

    // Questi tre sono toccati solo dal thread principale.
    private var waiters: [String: [(UIImage?) -> Void]] = [:]
    private var missing: Set<String> = []
    private var retryAfter: [String: Date] = [:]

    init() {
        memory.totalCostLimit = 160 * 1024 * 1024
        let cfg = URLSessionConfiguration.default
        cfg.httpMaximumConnectionsPerHost = 6
        cfg.timeoutIntervalForRequest = 20
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        session = URLSession(configuration: cfg)
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        folder = base.appendingPathComponent("MoonTiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func key(_ z: Int, _ x: Int, _ y: Int) -> String { "\(z)/\(x)/\(y)" }

    private func file(_ z: Int, _ x: Int, _ y: Int) -> URL {
        folder.appendingPathComponent("\(z)_\(x)_\(y).jpg")
    }

    /// Il tassello, se è già in memoria.
    func cached(_ z: Int, _ x: Int, _ y: Int) -> UIImage? {
        memory.object(forKey: key(z, x, y) as NSString)
    }

    /// Vero se il server ha risposto che il tassello non esiste.
    func isMissing(_ z: Int, _ x: Int, _ y: Int) -> Bool { missing.contains(key(z, x, y)) }

    /// Carica il tassello (da memoria, da disco o da Internet). Il completamento arriva sul thread principale.
    func load(_ z: Int, _ x: Int, _ y: Int, completion: @escaping (UIImage?) -> Void) {
        let k = key(z, x, y)
        if let img = memory.object(forKey: k as NSString) { completion(img); return }
        if missing.contains(k) { completion(nil); return }
        if let t = retryAfter[k], t > Date() { completion(nil); return }
        if waiters[k] != nil { waiters[k]?.append(completion); return }
        waiters[k] = [completion]
        let path = file(z, x, y)
        let url = MoonTileSource.url(z: z, x: x, y: y)
        io.async { [weak self] in
            guard let self else { return }
            if let data = try? Data(contentsOf: path), let img = UIImage(data: data) {
                let ready = img.preparingForDisplay() ?? img
                self.finish(k, ready, status: .ok)
                return
            }
            let task = self.session.dataTask(with: url) { data, response, error in
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if error == nil, code == 200, let data, let img = UIImage(data: data) {
                    try? data.write(to: path, options: .atomic)
                    self.finish(k, img.preparingForDisplay() ?? img, status: .ok)
                } else if code == 404 {
                    self.finish(k, nil, status: .missing)
                } else {
                    self.finish(k, nil, status: .transient)
                }
            }
            task.resume()
        }
    }

    private enum Status { case ok, missing, transient }

    private func finish(_ k: String, _ image: UIImage?, status: Status) {
        DispatchQueue.main.async {
            if let image {
                let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
                self.memory.setObject(image, forKey: k as NSString, cost: cost)
            } else if status == .missing {
                self.missing.insert(k)
                // un livello che non esiste sul server: da ora non lo si richiede più
                if let z = Int(k.split(separator: "/").first ?? ""), z > 3, z <= MoonTileSource.maxZoom {
                    MoonTileSource.maxZoom = z - 1
                }
            } else {
                self.retryAfter[k] = Date().addingTimeInterval(12)
            }
            let list = self.waiters.removeValue(forKey: k) ?? []
            for c in list { c(image) }
        }
    }

    // MARK: Spazio occupato

    func diskBytes() -> Int {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    func clearDisk() {
        memory.removeAllObjects()
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for f in files { try? FileManager.default.removeItem(at: f) }
        missing.removeAll()
        retryAfter.removeAll()
    }
}
