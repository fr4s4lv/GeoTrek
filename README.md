# GeoTrek

App iPhone (SwiftUI, iOS 17+).

Schede: Home (bussola a 4 modelli, altimetro barometro/GPS, coordinate, Comune/località, salva posizione, registra),
Percorso (tracker su mappa, funziona anche a schermo spento), Strumenti (barometro sensore/Internet, tachimetro,
distanza GPS/contapassi, livella, inclinometro, accelerometro e giroscopio, metro AR con LiDAR, convertitore di unità,
sestante con fotocamera, astrolabio a schermo intero con zoom e tocco, stelle con nome proprio e le 88 costellazioni, planetario con bussola e GPS, Luna con fasi e mappa fotografica), Punti salvati, Cronologia.

Per creare un IPA non firmato (per LiveContainer): ./make_ipa.sh

1. Apri `GeoTrek.xcodeproj` con Xcode 16 o successivo.
2. Target GeoTrek > Signing & Capabilities > scegli il tuo Team (va bene il tuo Apple ID). Se serve cambia il Bundle Identifier.
3. Collega l'iPhone, selezionalo come destinazione e premi Run (play).
   Sul telefono: Impostazioni > Privacy e sicurezza > Modalità sviluppatore (la prima volta).
4. Alla prima apertura concedi posizione, "Movimento e fitness" e fotocamera.

Nel simulatore funzionano solo interfaccia e coordinate simulate (Features > Location): bussola, barometro, livella,
contapassi e metro AR richiedono un iPhone reale. Il barometro da Internet usa Open-Meteo (nessuna chiave necessaria).

La sezione Luna scarica una sola volta la mappa NASA (LRO, pubblico dominio): 130 KB all'avvio, poi a richiesta 12 MB (4K) o 48 MB (8K).

Cielo: Pianeti (posizione, descrizione e storia di ciascuno), Astrologia (tema con segno, ascendente, case e pianeti), Stelle e costellazioni (con il Catalogo IAU), Luna, Astrolabio, Sestante.

## Novità: astrolabio, cielo più realistico, oroscopo cinese

- **Astrolabio a schermo intero**: un dito dentro il disco fa girare la rete e cambia ora e data (un giro = un giorno siderale); due dita spostano tutto, il pizzico zooma attorno al punto toccato. Il pulsante «1 dito» sceglie se il dito singolo gira la rete o sposta tutto. Menu «Salta»: ±giorno, settimana, mese, anno.
- **Più stelle e asterismi**: ingrandendo compaiono stelle fino alla 6ª magnitudine, tutte le 88 costellazioni, gli asterismi (tratteggiati in arancio) e la Via Lattea. Ogni elemento si spegne dal menu in alto. I dati (catalogo d3-celestial, licenza BSD-3-Clause, stelle dal catalogo XHIP) si scaricano la prima volta da Internet (file `SkyData.swift`) e restano sul telefono; senza rete l'app usa le 247 stelle con nome e gli asterismi integrati.
- **Astrologia → «Cinese»**: animale e elemento dell'anno lunare, data lunare, quattro pilastri (BaZi), equilibrio dei cinque elementi, affinità.
- **Scelta della città**: dopo «Cerca» compare un riquadro verde con luogo, coordinate, fuso, differenza da UTC e ora locale = ora UTC; se ci sono più omonimi un elenco permette di scegliere. Cambiando luogo l'ora scritta sull'orologio non cambia.

## Novità: strumenti per l'escursione

Nuovi strumenti nella scheda Strumenti:
- **Sole** (`SunView.swift`): alba, tramonto, mezzogiorno solare, crepuscoli (civile, nautico, astronomico), ora dorata e ora blu, grafico dell'altezza del Sole.
- **Meridiana** (`SundialView.swift`): ombra di un bastone verticale, direzione del Sole e metodi per orientarsi senza bussola.
- **Previsione dal barometro** (`WeatherOutlookView.swift`): tendenza del tempo con avviso di peggioramento.
- **Ritrova** (`FindView.swift`): «Segna qui» per salvare subito la posizione, «Torna a una posizione» (punti salvati dal più vicino, con freccia e distanza) e «Torna indietro» (`BacktrackView.swift`, per ripercorrere a ritroso un percorso). Si apre anche dalla Home e dal foglio «Salva posizione», che mostra i punti già salvati.
- **Formati di coordinate** (`CoordinateFormats.swift`): UTM, MGRS, Plus Code, Maidenhead, gradi e minuti, con copia; dalla Home il pulsante «Altri formati».
- **Emergenza** (`EmergencyView.swift`): posizione da inviare ai soccorsi, chiamata al 112, segnali di soccorso alpino.
- **GPX** (`GPX.swift`): nei percorsi salvati si importano file GPX (menu in alto) e dal dettaglio di un percorso lo si esporta e condivide.

## iPad e iPad Pro 12,9"

L'app ora gira nativamente su iPad (tutte le orientazioni). Anche su iPad c'è la barra a schede (in alto o in basso, secondo la versione di iPadOS) e ogni scheda ha la propria navigazione, così cambiando scheda si esce sempre dallo strumento aperto; il contenuto sta in una colonna larga e comoda, e gli Strumenti si dispongono su più colonne. Astrolabio, mappa del cielo e mappa lunare usano tutto lo schermo.

## Immagini delle costellazioni

Tavole in stile atlante celeste generate con Gemini (fornite dall'utente), ritagliate su sfondo trasparente in `GeoTrek/Art/` e adattate a posizione e dimensioni di ogni costellazione (centro e larghezza in gradi in `ConstellationArt.swift`). Si scelgono dal pannello opzioni (No / Al puntamento / Tutte).

### Crediti delle illustrazioni

Incisioni di Johannes Hevelius (*Firmamentum Sobiescianum*, 1690), pubblico dominio. Immagini con sfondo trasparente da NASA's Universe of Learning (https://universe-of-learning.org/contents/products/hevelius-images).

NASA's Universe of Learning materials are based upon work supported by NASA under award number NNX16AC65A to the Space Telescope Science Institute, working in partnership with Caltech/IPAC, Center for Astrophysics | Harvard & Smithsonian, and Jet Propulsion Laboratory. Any opinions, findings, and conclusions or recommendations expressed in this material are those of the author(s) and do not necessarily reflect the views of the National Aeronautics and Space Administration.

Condizioni d'uso: la politica di copyright di NASA's Universe of Learning (consultata il 15/11/2026) dice che, salvo indicazioni diverse, il materiale può essere usato liberamente come di pubblico dominio, chiedendo di citare NASA e il programma Universe of Learning. La disponibilità del materiale non implica l'approvazione di STScI per alcun uso privato, in particolare commerciale o fuorviante.

## Costellazioni: mappe, storie e costellazioni abolite
- `ConstellationMaps.json` (88 mappe: confini IAU, figure, stelle fino a mag 6, area esatta) e `AncientMaps.json` (22 costellazioni abolite) sono generati offline dal catalogo d3-celestial.
- `ConstellationStories*.swift`: storia, mito e osservazione per ognuna delle 88 costellazioni.
- `AncientConstellations.swift`: sezione «Antiche» (Stelle → Antiche) con mappa di localizzazione e incisioni di Hevelius in `Art/ancient_<id>.png`.
- Per aggiungere una tavola di Bayer a una costellazione abolita: inserire `Art/bayer_<id>.png` (id: Argo, Ant, Ans…); compare da sola nella scheda.

- `Art/guida_<id>.jpg`: ritagli (88) dalle carte di Roberto Mura, «Guida alle costellazioni – Carte delle stelle doppie e variabili» (2019), CC BY-SA 4.0. Il Deep Sky Hunter Atlas (© Vlasov, tutti i diritti riservati) non è incluso.

## Almanacco (Strumenti → Cielo)
Decima voce del gruppo Cielo. Santo del giorno e onomastici (`SaintsCalendar.swift`, dati dal Calendario Romano
Generale e dal Martirologio, sostituibili con quelli di Devotio), giorno dell'anno e giorni alla fine, alba/tramonto/durata
di giorno e notte per GPS o città scelta, Luna (fase, sorgere/tramonto, segno), segni zodiacali e oroscopo cinese,
stagioni e fasi lunari, feste civili e mobili (Pasqua), altri calendari, «Accadde oggi» da Wikipedia in italiano (online, con cache).
Importazione percorsi: GPX, KML (anche da Google My Maps) e GeoJSON.

## Fotografie (NOIRLab)
Art/foto_<sigla>.jpg (Serpente anche foto_Ser2.jpg): fotografie a grande campo di Eckhard Slawik, progetto 88 Constellations di NSF NOIRLab. Credito: «E. Slawik/NOIRLab/NSF/AURA/M. Zamani», licenza CC BY 4.0 (noirlab.edu/public/copyright). Versione senza etichette, ridotta a 1400 px.

Art/fotoe_<sigla>.jpg: la stessa fotografia con nomi, confini e figure (annotazioni IAU/Sky & Telescope), 1400 px.

## Carte IAU / Sky & Telescope
Le schede delle costellazioni mostrano la carta ufficiale IAU (Art/iau_<sigla>.jpg; per il Serpente anche iau_Ser2.jpg), prodotta con Sky & Telescope (Roger Sinnott, Rick Fienberg; figure di Alan MacRobert) e distribuita da NSF NOIRLab nel progetto 88 Constellations. Licenza: Creative Commons Attribution 4.0 International (CC BY 4.0), secondo le pagine IAU (iau.org, The Constellations) e NOIRLab (noirlab.edu/public/copyright): uso libero e gratuito purché il credito sia chiaro e visibile; non si può suggerire l'approvazione da parte di IAU o NOIRLab. Credito: «IAU and Sky & Telescope (Roger Sinnott, Rick Fienberg)».

## Luna: toponimi IAU
`GeoTrek/moon_names.json` contiene circa 8.900 nomi (crateri e crateri satelliti con lettera, come «Tycho C», mari, laghi, baie, monti, dorsa, rupi, valli, rime) ricavati dal Gazetteer USGS/IAU (planetarynames.wr.usgs.gov). Formato: [nome, lat, lon, diametro_km, tipo c/m/r]. `MoonCatalog.extended` lo legge all'avvio e salta i nomi già presenti nel catalogo curato.


## Impostazioni, crediti, privacy
- Ingranaggio in alto nella Home: nord geografico/magnetico, formato coordinate, schermo sempre acceso negli strumenti, tracciamento in background, crediti e licenze, cancellazione dei dati.
- `PrivacyInfo.xcprivacy`: manifest di privacy richiesto da Apple (posizione precisa per la funzione dell'app, nessun tracciamento).

## Funzionamento offline
- L'ultimo luogo noto viene salvato e mostrato (con nota) se manca la rete.
- Le foto Wikipedia già viste restano salvate nella cache dell'app (`OfflineCache.swift`).

## Accessibilità
- Bussola, altimetro, barometro, riquadri Strumenti e immagini hanno etichette VoiceOver; azione "Cambia modello" per gli strumenti.

## Widget e test
- Il codice è in `Extras/`; i passaggi per aggiungerli in Xcode sono in `Extras/LEGGIMI-Widget-e-Test.md`.

## Cielo (planetario) e Luna
- Via Lattea: più granulosa (3200 punti per fascia), luce calda verso il centro galattico, fasce di polvere scura.
- Stelle: 6 classi di colore, scintillio irregolare (più forte vicino all'orizzonte e per le stelle deboli), aloni e piccole croci di diffrazione per le più brillanti; sfondo sfumato verso l'orizzonte.
- Fasi lunari: tenendo premuto ~1 secondo sulla Luna si apre a tutto schermo (zoom con pizzico e doppio tocco, versione a 1600 px).

## Santi (da Devotio)
- `GeoTrek/Dati/calendario_santi.json` e `vite_santi.json` provengono da Devotio: santo principale con grado (Solennità, Festa, Memoria), forma straordinaria, santi del giorno, Martirologio Romano (circa 3300 voci), 4010 onomastici e 209 vite di santi consultabili nell'almanacco.
- `SaintsCalendar.swift` unisce questi dati con il calendario interno; la ricerca onomastici li usa tutti.

## Eventi del cielo
- Strumento «Stasera» e «Eventi» (Strumenti → Cielo, e dall'Almanacco): pianeti visibili un'ora dopo il tramonto, Luna, eclissi di Sole e di Luna dei prossimi 6 anni (serie di Meeus, tipo stimato), congiunzioni, sciami meteorici con disturbo della Luna, passaggi della ISS.
- ISS: elementi orbitali scaricati da CelesTrak e salvati; propagazione con precessione J2 (non SGP4 completo): precisione di qualche decina di secondi nei primi giorni.

## Figure sul planetario: Incisioni e Hevelius
- Opzioni del planetario → Stile: «Incisioni» (tavole originali) e «Hevelius» (74 tavole).
- Hevelius è ancorato a tre stelle per costellazione (file `Dati/hevelius_art.fab`, formato Stellarium): la trasformazione si calcola a ogni disegno, quindi restano allineate a qualsiasi zoom. Richiedono il catalogo stellare scaricato (lo stesso del planetario esteso).
- Le immagini sono in `Art/hevplate_*.png`.

## Build automatiche (GitHub Actions)

Il workflow `.github/workflows/build-ios.yml` compila l'IPA non firmato (per LiveContainer) e, in via sperimentale, una versione Mac Catalyst. Si avvia da **Actions → Build iOS → Run workflow** o a ogni push su `main`. I file si scaricano dalla sezione *Artifacts* della run.
