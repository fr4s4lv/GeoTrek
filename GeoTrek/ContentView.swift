import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case home, track, tools, places, history
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .home: return "Home"
        case .track: return "Percorso"
        case .tools: return "Strumenti"
        case .places: return "Punti"
        case .history: return "Cronologia"
        }
    }
    var symbol: String {
        switch self {
        case .home: return "location.north.line.fill"
        case .track: return "figure.hiking"
        case .tools: return "wrench.and.screwdriver.fill"
        case .places: return "mappin.and.ellipse"
        case .history: return "clock.arrow.circlepath"
        }
    }
}

struct ContentView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selection: AppTab = .home

    @ViewBuilder
    private func screen(_ tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .track: TrackView()
        case .tools: ToolsView()
        case .places: PlacesView()
        case .history: HistoryView()
        }
    }

    var body: some View {
        // Stessa barra di schede su iPhone e iPad: ogni scheda ha il proprio percorso di navigazione,
        // quindi cambiando scheda si esce sempre dallo strumento aperto.
        TabView(selection: $selection) {
            ForEach(AppTab.allCases) { tab in
                content(tab)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab)
            }
        }
        .tint(Theme.brass)
    }

    @ViewBuilder
    private func content(_ tab: AppTab) -> some View {
        if sizeClass == .regular {
            // iPad: contenuto centrato in una colonna comoda da leggere
            ZStack {
                Theme.background.ignoresSafeArea()
                screen(tab)
                    .frame(maxWidth: 1000)
            }
        } else {
            screen(tab)
        }
    }
}
