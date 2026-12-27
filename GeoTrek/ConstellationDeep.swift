import Foundation

/// Approfondimenti: storia della costellazione (fonti e cartografia), astronomia, letteratura e arte.
struct ConstellationDeep {
    let history: String
    let science: String
    let lit: String
}

func dp(_ history: String, _ science: String, _ lit: String) -> ConstellationDeep {
    ConstellationDeep(history: history, science: science, lit: lit)
}

enum ConstellationDeepData {
    static let all: [String: ConstellationDeep] = {
        var d: [String: ConstellationDeep] = [:]
        for part in [partA, partB, partC, partD] {
            d.merge(part) { first, _ in first }
        }
        return d
    }()
}
