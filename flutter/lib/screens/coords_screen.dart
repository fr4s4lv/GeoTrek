import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/coords.dart';
import '../core/scope.dart';
import 'sky_common.dart';

class CoordsScreen extends StatelessWidget {
  const CoordsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).place;
    return ListenableBuilder(
      listenable: place,
      builder: (context, _) => skyScaffold('Formati di coordinate', [
        for (final r in allFormats(place.lat, place.lon))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(r.$1, style: const TextStyle(color: Colors.white60, fontSize: 12))),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r.$2));
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(content: Text('Copiato'), duration: Duration(milliseconds: 1200)));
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
            'Posizione: quella della Home (GPS o inserita a mano). UTM e MGRS sono usati da mappe escursionistiche, soccorso e militari; il Plus Code si incolla direttamente in Google Maps.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
      ]),
    );
  }
}
