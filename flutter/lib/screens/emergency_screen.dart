import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/coords.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';

class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});
  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  bool copied = false;

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).place;
    return ListenableBuilder(
      listenable: place,
      builder: (context, _) {
        final lat = place.lat, lon = place.lon;
        final text = 'Ho bisogno di aiuto. La mia posizione:\n'
            '${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}\n'
            'UTM ${utmString(lat, lon)}\nPlus Code ${plusCode(lat, lon)}\n${mapsLink(lat, lon)}';
        return skyScaffold('Emergenza', [
          Card(
            color: GT.signal.withOpacity(0.22),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Numero unico di emergenza: 112', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text(
                  'In Italia il soccorso alpino si attiva col 112 (o il 118). Se non c\'è campo, il 112 funziona anche con la rete di un altro operatore.',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          infoCard('La tua posizione', [
            Text('${lat.toStringAsFixed(5)}° ${lat >= 0 ? 'N' : 'S'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 20, fontWeight: FontWeight.w600)),
            Text('${lon.abs().toStringAsFixed(5)}° ${lon >= 0 ? 'E' : 'O'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('UTM  ${utmString(lat, lon)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            Text('Plus Code  ${plusCode(lat, lon)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            if (place.manual) const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Posizione inserita a mano: verificala prima di comunicarla.', style: TextStyle(color: GT.signal, fontSize: 12)),
            ),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              setState(() => copied = true);
            },
            icon: Icon(copied ? Icons.check : Icons.copy),
            label: Text(copied ? 'Testo copiato: incollalo in un messaggio' : 'Copia il messaggio con la posizione'),
          ),
          const SizedBox(height: 12),
          infoCard('Segnale di soccorso alpino', [
            const Text(
              'Sei segnali al minuto, con voce, fischietto o luce (uno ogni dieci secondi), poi un minuto di pausa. La risposta dei soccorritori è di tre segnali al minuto. Ripeti finché non arrivano.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 6),
            const Text(
              'Resta fermo e visibile, copriti, e tieni il telefono in risparmio energetico: la posizione resta comunque a portata di mano qui.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ]),
        ]);
      },
    );
  }
}
