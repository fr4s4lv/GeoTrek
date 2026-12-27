import SwiftUI

/// Costellazione non più in uso, abolita o assorbita dalle 88 moderne (IAU, 1922–1930).
struct AncientConstellation: Identifiable {
    let id: String          // chiave in AncientMaps.json
    let latin: String
    let italian: String
    let author: String
    let year: Int
    let where_: String      // dove si trovava, in termini delle costellazioni attuali
    let story: String
    let bayer: String       // rapporto con l'atlante di Bayer (Uranometria, 1603)
    let hasHevelius: Bool   // immagine originale di Hevelius disponibile nell'app
}

enum AncientCatalog {
    static let all: [AncientConstellation] = [
        AncientConstellation(id: "Argo", latin: "Argo Navis", italian: "La nave Argo",
            author: "Antichità (Eudosso, Tolomeo)", year: 150,
            where_: "Oggi divisa in Carena, Poppa, Vele (e Bussola).",
            story: "Era la grande nave di Giasone e degli Argonauti, partiti alla ricerca del vello d’oro. Tolomeo la elencò come una sola costellazione di 45 stelle; era talmente grande, oltre 1800 gradi quadrati, da superare ogni altra. Nel 1752 Nicolas-Louis de Lacaille la divise in Carena, Poppa e Vele, perché troppo ingombrante per le carte, e nel 1930 la IAU confermò la divisione. Per questo le stelle di queste tre costellazioni hanno lettere greche non consecutive: α e β sono nella Carena, γ nelle Vele, ζ nella Poppa, e così via, perché la numerazione di Bayer era stata fatta sull’intera nave.",
            bayer: "È l’unica costellazione oggi abolita che compare come tale nella Uranometria di Bayer (1603), con le stelle indicate dalle lettere.",
            hasHevelius: true),
        AncientConstellation(id: "Ant", latin: "Antinous", italian: "Antinoo",
            author: "Associata a Tolomeo; resa autonoma da Tycho Brahe", year: 1602,
            where_: "Parte meridionale dell’Aquila, vicino allo Scudo.",
            story: "Il giovane bitinio Antinoo era il favorito dell’imperatore Adriano, e morì annegato nel Nilo nel 130 d.C. Adriano ne fece un dio e fondò una città in suo nome; un gruppo di stelle accanto all’Aquila gli fu intitolato. Tolomeo le considerava «informi», cioè non assegnate a nessuna figura, accanto all’Aquila. Tycho Brahe le rese una costellazione a sé (1602), seguito da Hevelius, che raffigurò un giovane alato con arco e frecce. Rimase in uso fino all’Ottocento e fu assorbita dall’Aquila con la riforma della IAU.",
            bayer: "Nella tavola dell’Aquila di Bayer il giovane è raffigurato accanto all’aquila: è la figura di Antinoo, che Bayer non separa ancora dall’Aquila.",
            hasHevelius: true),
        AncientConstellation(id: "Ans", latin: "Anser (Vulpecula cum Anser)", italian: "L’Oca (con la Volpetta)",
            author: "Johannes Hevelius", year: 1687,
            where_: "Oggi la Volpetta (Vulpecula).",
            story: "Hevelius disegnò una volpe che porta in bocca un’oca, la «Vulpecula cum Ansere». Nel tempo l’oca scomparve dalle carte e rimase solo la Volpetta. È un caso tipico delle costellazioni introdotte nel Seicento: nate per riempire gli spazi vuoti tra le figure antiche, trattate poi senza riguardo dagli astronomi successivi. L’oca ha una stella: Anser, nome proprio di α Vulpeculae.",
            bayer: "Non è nell’atlante di Bayer, perché nata ottant’anni dopo.",
            hasHevelius: true),
        AncientConstellation(id: "TrM", latin: "Triangulum Minus", italian: "Triangolo Minore",
            author: "Johannes Hevelius", year: 1687,
            where_: "Assorbito dal Triangolo, vicino all’Ariete.",
            story: "Hevelius aggiunse al Triangolo di Tolomeo un secondo triangolo più piccolo, con tre stelle deboli accanto. Non fu mai riconosciuto dalla IAU: oggi le sue stelle appartengono al Triangolo.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: true),
        AncientConstellation(id: "MuB", latin: "Musca Borealis", italian: "Mosca Boreale (Ape)",
            author: "Bode (da Lalande)", year: 1782,
            where_: "Sopra l’Ariete, oggi in parte nel Triangolo.",
            story: "Chiamata anche «Apis», l’Ape, fu introdotta da Bode e tolta in seguito dalle carte per evitare confusione con la Mosca australe. Era una piccola figura vicino all’Ariete, fatta di stelle deboli. Il nome compare ancora su carte dell’Ottocento.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: true),
        AncientConstellation(id: "Cer", latin: "Cerberus", italian: "Cerbero",
            author: "Johannes Hevelius", year: 1687,
            where_: "Mano di Ercole, oggi nella costellazione di Ercole.",
            story: "Il cane a tre teste che guardava l’Ade fu portato da Ercole nell’ultima delle sue fatiche. Hevelius lo disegnò nella mano dell’eroe, come tre serpenti in un solo corpo. Fu accolto da Bode e poi sparì dai cataloghi nel corso dell’Ottocento.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Maen", latin: "Mons Maenalus", italian: "Monte Menalo",
            author: "Johannes Hevelius", year: 1687,
            where_: "Sotto i piedi del Boote.",
            story: "Il Menalo è un monte dell’Arcadia sacro a Pan. Hevelius lo disegnò come un monte con alberi, appena sotto Boote, che lo calpesta. Rimase in uso nelle carte dell’Ottocento, poi scomparve. Alcune sue stelle sono oggi nel Boote, altre nella Vergine.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "QuM", latin: "Quadrans Muralis", italian: "Quadrante Murale",
            author: "Jérôme Lalande", year: 1795,
            where_: "Tra il Boote e il Drago.",
            story: "Il quadrante murale era il grande strumento fisso con cui gli astronomi misuravano l’altezza delle stelle sul meridiano. Lalande, che ne fece costruire uno, gli dedicò una costellazione nel suo catalogo del 1795. Anche se la costellazione è scomparsa, il nome sopravvive in uno sciame di meteore, le Quadrantidi, che si osservano ai primi di gennaio.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Fel", latin: "Felis", italian: "Gatto",
            author: "Jérôme Lalande", year: 1799,
            where_: "Tra l’Idra e la Pompa, oggi parti dell’Idra e della Pompa pneumatica.",
            story: "Lalande, noto per l’affetto verso i gatti, ne mise uno in cielo tra Idra e Pompa pneumatica nel 1799. La costellazione fu ripresa da pochi e fu presto abolita.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "CuM", latin: "Custos Messium", italian: "Custode delle Messi",
            author: "Jérôme Lalande", year: 1775,
            where_: "Tra Cassiopea, Cefeo e la Giraffa.",
            story: "Lalande la dedicò a Charles Messier, il cacciatore di comete, il cui nome è oggi legato al celebre catalogo di nebulose e ammassi. Il nome latino, «guardiano delle messi», richiama il cognome Messier. Compare in carte dell’Ottocento, poi viene dimenticata.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "HoF", latin: "Honores Friderici", italian: "Onori di Federico",
            author: "Johann Elert Bode", year: 1787,
            where_: "Tra Andromeda, Cassiopea e la Lucertola.",
            story: "Bode la dedicò a Federico II il Grande di Prussia, morto l’anno prima, con una spada, una penna e un ramo d’alloro che simboleggiavano le sue imprese militari e culturali. Fa parte di una serie di costellazioni «di corte», come Sceptrum Brandenburgicum, scomparse con il tramonto del mecenatismo regale.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Scp", latin: "Sceptrum Brandenburgicum", italian: "Scettro di Brandeburgo",
            author: "Gottfried Kirch", year: 1688,
            where_: "Parte dell’Eridano, vicino alla Lepre.",
            story: "Kirch la dedicò a Federico III, elettore di Brandeburgo, per ottenerne la protezione dell’Accademia delle Scienze di Berlino. La figura era un grosso scettro con un’aquila. Compare nell’Uranographia di Bode, ma scompare dai cataloghi successivi.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "TaP", latin: "Taurus Poniatovii", italian: "Toro di Poniatowski",
            author: "Marcin Poczobut", year: 1777,
            where_: "Parte dell’Ofiuco, vicino all’Aquila.",
            story: "Il gesuita polacco Poczobut dedicò questa costellazione al re Stanislao II Poniatowski, nello stemma del quale c’era un toro. Rimase in uso per alcuni decenni, poi fu abolita.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "GlA", latin: "Globus Aerostaticus", italian: "Pallone aerostatico",
            author: "Jérôme Lalande", year: 1798,
            where_: "Tra il Microscopio e il Capricorno.",
            story: "Il pallone ad aria calda dei fratelli Montgolfier (1783) fu celebrato da Lalande con una costellazione apposta. La costellazione sparì dalle carte quando i confini furono fissati dalla IAU.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "MaE", latin: "Machina Electrica", italian: "Macchina elettrica",
            author: "Johann Elert Bode", year: 1800,
            where_: "Parte dello Scultore.",
            story: "Bode ne fece una macchina elettrostatica a disco, come quelle usate nei laboratori del Settecento per gli esperimenti sull’elettricità. Fu una delle ultime costellazioni di strumenti scientifici e di fatto una piccola variante del vicino Scultore, assorbita da questo.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "OfT", latin: "Officina Typographica", italian: "Officina tipografica",
            author: "Johann Elert Bode", year: 1801,
            where_: "Tra le Vele e la Carena.",
            story: "Bode la dedicò alla stampa, invenzione che aveva fatto circolare le conoscenze scientifiche. Si trovava nella parte meridionale della vecchia Argo. Non resistette alla riforma della IAU.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "LoF", latin: "Lochium Funis", italian: "Corda del solcometro",
            author: "Johann Elert Bode", year: 1801,
            where_: "Nelle Vele e nella Poppa.",
            story: "Il solcometro era lo strumento che i marinai usavano per misurare la velocità della nave: una cordicella con nodi gettata in mare. Bode la collocò accanto alla nave Argo, in omaggio alla navigazione.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "TeH", latin: "Telescopium Herschelii", italian: "Telescopio di Herschel",
            author: "Maximilian Hell", year: 1781,
            where_: "Tra Auriga, Gemelli e Lince.",
            story: "Hell, direttore dell’osservatorio di Vienna, dedicò una costellazione al grande telescopio di William Herschel, che aveva scoperto Urano nel 1781. Il disegno riproduceva lo strumento a quattro sostegni. Nello stesso anno Hell propose anche l’Arpa di Giorgio.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Ran", latin: "Rangifer", italian: "Renna",
            author: "Pierre Le Monnier", year: 1736,
            where_: "Tra la Giraffa e Cassiopea.",
            story: "Le Monnier partecipò alla spedizione in Lapponia di Maupertuis per misurare la lunghezza di un grado di meridiano. In ricordo del viaggio disegnò una renna, attaccata a una slitta, nella regione polare del cielo. La figura fu ripresa in seguito da altri cartografi.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Sol", latin: "Turdus Solitarius", italian: "Tordo solitario",
            author: "Pierre Le Monnier", year: 1776,
            where_: "Tra Idra, Corvo e Bilancia.",
            story: "Le Monnier la introdusse nel 1776 per riempire uno spazio vuoto in questa zona del cielo, vicino all’Idra. Il nome si riferisce al «solitario», un uccello estinto dell’isola di Rodrigues, nell’oceano Indiano, secondo alcuni autori. La costellazione non ebbe successo.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Psa", latin: "Harpa Georgii", italian: "Arpa di Giorgio",
            author: "Maximilian Hell", year: 1781,
            where_: "Tra Eridano e Orione (oggi in Eridano).",
            story: "Hell dedicò l’Arpa al re inglese Giorgio III, mecenate di Herschel, in onore della scoperta di Urano. Fu uno dei molti tentativi di rendere omaggio ai sovrani con il cielo. Compare nelle carte per pochi anni.",
            bayer: "Non è nell’atlante di Bayer.",
            hasHevelius: false),
        AncientConstellation(id: "Rob", latin: "Robur Carolinum", italian: "Quercia di Carlo",
            author: "Edmond Halley", year: 1679,
            where_: "Nella Carena e nelle Vele (già parte di Argo).",
            story: "Halley, durante il soggiorno a Sant’Elena per catalogare le stelle australi, dedicò una costellazione al re Carlo II d’Inghilterra, alla quercia nella quale, secondo la leggenda, il sovrano si era nascosto dopo la sconfitta di Worcester. Fu la prima di una serie di costellazioni «di corte» ed è anche tra le più grandi di quelle abolite.",
            bayer: "Non è nell’atlante di Bayer, che precede di ottant’anni la spedizione di Halley.",
            hasHevelius: false),
    ]
}

// MARK: - Elenco

struct AncientConstellationListView: View {
    @EnvironmentObject private var sensors: SensorManager

    var body: some View {
        let here = observer(sensors)
        let items = AncientCatalog.all.sorted { $0.year < $1.year }
        List {
            Section {
                Text("Costellazioni proposte in passato e non più riconosciute dalla IAU. Per ognuna: dove si trovava, una mappa e la storia; per cinque c’è l’incisione originale di Hevelius.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
            }
            Section("\(items.count) costellazioni abolite") {
                ForEach(items) { a in
                    NavigationLink {
                        AncientConstellationDetailView(item: a, lat: here.lat, lon: here.lon)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(a.italian).font(.headline)
                            Text("\(a.latin) · \(a.author), \(a.year)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
            }
        }
        .scrollContentBackground(.hidden)
    }
}

// MARK: - Scheda

struct AncientConstellationDetailView: View {
    let item: AncientConstellation
    let lat: Double
    let lon: Double

    var body: some View {
        let map = MapStore.ancient[item.id]
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.italian).font(.system(size: 32, weight: .semibold, design: .serif))
                    Text(item.latin).font(.subheadline).foregroundStyle(Theme.brass)
                    Text("\(item.author), \(item.year)").font(.caption).foregroundStyle(.secondary)
                }
                .card()

                if let m = map {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Dove si trovava").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        ConstellationChartView(data: m, fieldDeg: m.w ?? 30, labelMaxMag: 4.2, showGreek: false,
                                   highlightRadius: m.r, highlightTitle: item.latin)
                        Text(item.where_).font(.subheadline)
                        Text("Il cerchio rosso indica la zona occupata dalla costellazione; le linee dorate sono i confini delle costellazioni moderne.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Storia").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Text(item.story).font(.body)
                }
                .card()

                heveliusCard
                bayerCard
                HistoricPlateCards(id: item.id, name: item.italian, ancient: true)
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(item.italian)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var heveliusCard: some View {
        if item.hasHevelius, let img = ConstellationArt.image("ancient_" + item.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Incisione di Hevelius (1690)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                ZoomableThumbnail(image: img, title: item.italian, dark: true)
                Text("Dalla «Firmamentum Sobiescianum» di Johannes Hevelius, atlante pubblicato postumo nel 1690.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    @ViewBuilder
    private var bayerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bayer, Uranometria (1603)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            if let img = ConstellationArt.bayer(item.id) {
                ZoomableThumbnail(image: img, title: "Bayer · " + item.italian, dark: false)
            }
            Text(item.bayer).font(.subheadline)
        }
        .card()
    }
}
