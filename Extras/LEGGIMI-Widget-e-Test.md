# Widget e test: come aggiungerli in Xcode

I file in questa cartella NON fanno parte dell'app finché non crei i due target qui sotto.
L'app funziona normalmente anche senza.

## 1. Widget

1. Xcode → File → New → Target… → **Widget Extension**. Nome: `GeoTrekWidget`. Togli la spunta a "Include Live Activity" e "Include Configuration App Intent".
2. Se Xcode chiede di attivare lo schema, rispondi Activate.
3. Nel nuovo gruppo `GeoTrekWidget` elimina i file creati da Xcode (di solito `GeoTrekWidget.swift`, `GeoTrekWidgetBundle.swift`, eventuali `…LiveActivity` e `…Control`) → Move to Trash.
4. Trascina `Extras/Widget/GeoTrekWidget.swift` nel gruppo `GeoTrekWidget`, con la spunta solo sul target GeoTrekWidget.
5. Seleziona `GeoTrek/SharedSnapshot.swift` → pannello destro (File Inspector) → Target Membership: spunta **anche** GeoTrekWidget.
6. **App Group** (serve su entrambi i target): target GeoTrek → Signing & Capabilities → + Capability → App Groups → + → `group.com.example.GeoTrek`. Ripeti identico per il target GeoTrekWidget.
   Se cambi il Bundle Identifier dell'app, cambia anche `groupID` in `SharedSnapshot.swift`.
7. Il deployment target del widget deve essere iOS 17.0.
8. Avvia l'app, vai in Home, esci dall'app (i dati vengono salvati quando passa in secondo piano), poi aggiungi il widget dalla schermata Home.

## 2. Test

1. File → New → Target… → **Unit Testing Bundle**. Nome: `GeoTrekTests`, Target to be Tested: GeoTrek.
2. Elimina il file di esempio creato da Xcode.
3. Trascina `Extras/Tests/GeoTrekTests.swift` nel gruppo `GeoTrekTests` (target GeoTrekTests).
4. Cmd+U per lanciarli. Se un test sulle coordinate o sulla Luna fallisce per poco, mandami l'errore: i valori attesi sono approssimati.
