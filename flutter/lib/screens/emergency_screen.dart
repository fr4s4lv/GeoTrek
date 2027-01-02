import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/geocode.dart';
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
  String? locality;
  String? _key;

  void _name(double lat, double lon) {
    final k = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
    if (k == _key) return;
    _key = k;
    reverseName(lat, lon).then((n) {
      if (mounted && n != null) setState(() => locality = n);
    });
  }

  Future<void> _open(Uri u) async {
    try {
      if (await launchUrl(u, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Non posso aprire questa app su questo dispositivo')));
  }

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).place;
    return ListenableBuilder(
      listenable: place,
      builder: (context, _) {
        final lat = place.lat, lon = place.lon;
        _name(lat, lon);
        final now = DateTime.now();
        final when = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        final alt = place.fixed && !place.manual && place.accuracy != null ? '\nQuota ${place.alt.round()} m (GPS)' : '';
        final acc = place.accuracy != null && !place.manual ? '\nPrecisione ±${place.accuracy!.round()} m' : '';
        final text = 'Ho bisogno di aiuto. La mia posizione ($when):\n'
            '${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}$alt$acc\n'
            '${locality == null ? '' : 'Zona: $locality\n'}'
            'UTM ${utmString(lat, lon)}\nPlus Code ${plusCode(lat, lon)}\n${mapsLink(lat, lon)}';
        final say = 'Sono in ${locality ?? 'una zona di cui non conosco il nome'}. '
            'Latitudine ${lat.abs().toStringAsFixed(5).replaceAll('.', ' virgola ')} ${lat >= 0 ? 'nord' : 'sud'}, '
            'longitudine ${lon.abs().toStringAsFixed(5).replaceAll('.', ' virgola ')} ${lon >= 0 ? 'est' : 'ovest'}'
            '${place.fixed && !place.manual && place.accuracy != null ? ', quota ${place.alt.round()} metri' : ''}. '
            'Il Plus Code è ${plusCode(lat, lon)}.';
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
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(onPressed: () => _open(Uri.parse('sms:?body=${Uri.encodeComponent(text)}')), icon: const Icon(Icons.sms), label: const Text('SMS')),
            FilledButton.tonalIcon(onPressed: () => _open(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}')), icon: const Icon(Icons.chat), label: const Text('WhatsApp')),
            FilledButton.tonalIcon(
              onPressed: () async {
                try {
                  await Share.share(text, subject: 'Posizione di soccorso');
                } catch (_) {
                  await Clipboard.setData(ClipboardData(text: text));
                  setState(() => copied = true);
                }
              },
              icon: const Icon(Icons.ios_share),
              label: const Text('Condividi'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: GT.signal),
              onPressed: () => _open(Uri(scheme: 'tel', path: '112')),
              icon: const Icon(Icons.call),
              label: const Text('Chiama il 112'),
            ),
          ]),
          const SizedBox(height: 12),
          infoCard('Cosa dire al telefono', [
            Text(say, style: const TextStyle(height: 1.4)),
            const SizedBox(height: 6),
            const Text('Parla lentamente e ripeti i numeri. Di\' che cosa è successo, quante persone sono coinvolte e se qualcuno è ferito.', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ]),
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
