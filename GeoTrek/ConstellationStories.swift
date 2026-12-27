import Foundation

/// Epoca di origine di una costellazione.
enum ConstellationEra: Int, CaseIterable, Identifiable {
    case antica, rinascimento, settecento

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .antica: return "Antiche (Tolomeo e prima)"
        case .rinascimento: return "Cinquecento e Seicento"
        case .settecento: return "Settecento"
        }
    }

    var short: String {
        switch self {
        case .antica: return "Antica"
        case .rinascimento: return "XVI–XVII sec."
        case .settecento: return "XVIII sec."
        }
    }
}

/// Testi di una scheda: origine del nome, storia e mito, cosa osservare.
struct ConstellationStory {
    let origin: String
    let era: ConstellationEra
    let story: String
    let sky: String
}

func cs(_ origin: String, _ era: ConstellationEra, _ story: String, _ sky: String) -> ConstellationStory {
    ConstellationStory(origin: origin, era: era, story: story, sky: sky)
}

enum ConstellationStories {
    static let all: [String: ConstellationStory] = {
        var d: [String: ConstellationStory] = [:]
        for part in [partA, partB, partC] {
            d.merge(part) { first, _ in first }
        }
        return d
    }()

    /// Le tredici costellazioni attraversate dal Sole (zodiaco astronomico, con Ofiuco).
    static let zodiac: Set<String> = ["Ari", "Tau", "Gem", "Cnc", "Leo", "Vir", "Lib", "Sco", "Oph", "Sgr", "Cap", "Aqr", "Psc"]
}
