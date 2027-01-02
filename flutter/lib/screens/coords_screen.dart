import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/coords.dart';
import '../core/geocode.dart';
import '../core/scope.dart';
import '../core/store.dart';
import 'sky_common.dart';

class CoordsScreen extends StatefulWidget {
  const CoordsScreen({super.key});
  @override
  State<CoordsScreen> createState() => _CoordsScreenState();
}

class _CoordsScreenState extends State<CoordsScreen> {
  final q = TextEditingController();
  List<GeoHit> hits = [];
  GeoHit? chosen;
  bool busy = false;
  String? msg;

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  void _toast(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t), duration: const Duration(milliseconds: 1500)));

  Future<void> _search() async {
    final text = q.text.trim();
    if (text.isEmpty) return;
    setState(() {
      busy = true;
      msg = null;
      hits = [];
      chosen = null;
    });
    // coordinate scritte a mano: "41,9028 12,4964"
    final nums = RegExp(r'-?\d+(?:[.,]\d+)?').allMatches(text).map((m) => double.parse(m.group(0)!.replaceAll(',', '.'))).toList();
    if (nums.length == 2 && nums[0].abs() <= 90 && nums[1].abs() <= 180 && !RegExp(r'[A-Za-z]{3,}').hasMatch(text)) {
      final lat = nums[0], lon = nums[1];
      final name = await reverseName(lat, lon);
      setState(() {
        chosen = GeoHit(name ?? 'Coordinate inserite', lat, lon);
        busy = false;
      });
      return;
    }
    final r = await searchPlace(text);
    setState(() {
      busy = false;
      hits = r ?? [];
      msg = r == null ? 'Ricerca non riuscita: serve la connessione a internet.' : (r.isEmpty ? 'Nessun luogo trovato.' : null);
      if (r != null && r.length == 1) chosen = r.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final place = s.place;
    return ListenableBuilder(
      listenable: place,
      builder: (context, _) {
        final lat = chosen?.lat ?? place.lat, lon = chosen?.lon ?? place.lon;
        return skyScaffold('Formati di coordinate', [
          TextField(
            controller: q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Cerca un luogo o scrivi le coordinate',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          if (busy) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
          if (msg != null) Padding(padding: const EdgeInsets.all(8), child: Text(msg!, style: const TextStyle(color: Colors.white60))),
          if (hits.length > 1)
            for (final h in hits)
              Card(child: ListTile(leading: const Icon(Icons.place), title: Text(h.name, maxLines: 2, overflow: TextOverflow.ellipsis), onTap: () => setState(() {
                    chosen = h;
                    hits = [];
                  }))),
          if (chosen != null)
            Card(
              color: Colors.white10,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(chosen!.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    FilledButton.tonalIcon(
                      onPressed: () {
                        place.setManual(chosen!.lat, chosen!.lon, chosen!.short);
                        _toast('Posizione impostata');
                      },
                      icon: const Icon(Icons.my_location, size: 18),
                      label: const Text('Usa come posizione'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        s.store.places.insert(0, SavedPlace(chosen!.short, '', chosen!.lat, chosen!.lon, 0, DateTime.now()));
                        await s.store.save();
                        _toast('Punto salvato');
                      },
                      icon: const Icon(Icons.add_location_alt, size: 18),
                      label: const Text('Salva punto'),
                    ),
                    TextButton(onPressed: () => setState(() => chosen = null), child: const Text('Torna alla mia posizione')),
                  ]),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          for (final r in allFormats(lat, lon))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(r.$1, style: const TextStyle(color: Colors.white60, fontSize: 12))),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: r.$2));
                        _toast('Copiato');
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copia'),
                    ),
                  ]),
                  SelectableText(r.$2, style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w500)),
                ]),
              ),
            ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Senza ricerca si usa la posizione della Home (GPS o inserita a mano). UTM e MGRS sono usati da mappe escursionistiche, soccorso e militari; il Plus Code si incolla direttamente in Google Maps.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
        ]);
      },
    );
  }
}
