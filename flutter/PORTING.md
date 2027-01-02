# Stato del porting

- [x] Struttura, tema, rilevamento sensori, posizione (GPS/rete o manuale)
- [x] Scheda Strumenti con gruppi e strumenti disattivati se manca il sensore
- [x] Convertitore (13 categorie, dati generati da Units.swift)
- [x] Almanacco: santi del giorno (Novus/Vetus), onomastici, vite, Martirologio (restano: stagioni, prossime eclissi/meteore)
- [x] Luna: fasi, orari, prossime fasi (restano: mappa, crateri, zoom)
- [x] Sole (alba, tramonto, crepuscoli) e Pianeti (posizioni, dati, storia)
- [x] Eventi del cielo: eclissi, congiunzioni, meteore, «Stasera nel cielo» (resta: ISS)
- [x] Stelle (247 con nome, etimologia, storia) e 88 costellazioni con mito (restano: catalogo IAU, costellazioni antiche, testi lunghi)
- [x] Planetario base: stelle colorate, costellazioni, Via Lattea, Sole/Luna/pianeti, orizzonte, zoom e trascinamento (restano: tavole illustrate, sensori, realismo avanzato, nomi)
- [x] Formati di coordinate (UTM, MGRS, Plus Code, Maidenhead) ed Emergenza
- [x] Livella, inclinometro, accelerometro e giroscopio, tachimetro, distanza
- [x] Barometro (sensore o Open-Meteo, 7 unità) e previsione dalla tendenza
- [x] Punti salvati, Cronologia (CSV), Ritrova (freccia con bussola), Percorso (registrazione, salita/discesa, GPX)
- [x] ISS (passaggi da CelesTrak)
- [x] Sestante (senza immagine della fotocamera) e Meridiana con bussola
- [x] Impostazioni (schermo acceso, catalogo, elimina dati) e Crediti e licenze
- [x] Mappa lunare (mosaico NASA LRO, 8964 nomi IAU, ricerca, zoom)
- [x] Astrologia occidentale (tema di nascita, cielo di adesso, 4 sistemi di case, aspetti, ruota)
- [x] Astrolabio, oroscopo cinese (anno lunare calcolato dall'astronomia, quattro pilastri); Metro non disponibile fuori da iOS
- [x] Globo lunare (sfera texturizzata, rotazione, illuminazione di fase)
- [x] Catalogo IAU (664 nomi), costellazioni antiche con mappa, schede lunghe delle 88 costellazioni (mito, storia, letteratura, astronomia, oggetti)
- [x] Zoom sulle fasi (pressione prolungata), sensori nel planetario, foto Wikipedia degli oggetti notevoli
- [ ] (nessuna voce residua nota) metro (richiede LiDAR/AR)

## Immagini
Le immagini (cartella `GeoTrek/Art`, circa 178 MB) non sono duplicate nel repository: il workflow le copia in `flutter/assets/art/` prima della build.
Sono usate nelle schede delle costellazioni (carte IAU, fotografie, carte dettagliate, Bayer, Hevelius, Jamieson), nelle costellazioni antiche e nel planetario (tavole d'atlante e Hevelius ancorato alle stelle, menu regolazioni).

## Aggiunte di gennaio 2027
- Mappa offline (carte OpenStreetMap / OpenTopoMap salvate sul dispositivo), punti e percorsi sulla mappa.
- Percorsi: profilo altimetrico interattivo, tempo in movimento, pendenza massima, tempo stimato (Naismith), importazione ed esportazione GPX, Ritrova a ritroso lungo un tragitto.
- Rotta (direzione da seguire, anche verso un punto), nord geografico con declinazione magnetica WMM2025 (valida 2025–2030).
- Luce del giorno (ora dorata, ora blu, conto alla rovescia).
- Barometro: 48 ore di storico e avviso di calo rapido. SOS: SMS, WhatsApp, condivisione, chiamata al 112 e testo da dettare.
- Coordinate: ricerca di un luogo per nome. Convertitore: pendenza, ritmo, cucina.
- Non fatto: avvisi (notifiche) prima del tramonto.
