import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../core/scope.dart';
import '../core/sky_data.dart';
import '../core/theme.dart';
import 'sky_common.dart';

/// Schermo sempre acceso negli strumenti, se l'utente non lo ha disattivato.
Future<bool> keepAwakePref() async => (await SharedPreferences.getInstance()).getBool('keepAwake') ?? true;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool keepAwake = true;
  bool deleted = false;

  @override
  void initState() {
    super.initState();
    keepAwakePref().then((v) => mounted ? setState(() => keepAwake = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return skyScaffold('Impostazioni', [
      Card(
        child: SwitchListTile(
          title: const Text('Schermo sempre acceso'),
          subtitle: const Text('Lo schermo resta acceso mentre usi GeoTrek (consuma più batteria).'),
          value: keepAwake,
          onChanged: (v) async {
            setState(() => keepAwake = v);
            (await SharedPreferences.getInstance()).setBool('keepAwake', v);
            v ? WakelockPlus.enable() : WakelockPlus.disable();
          },
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_download),
          title: const Text('Riscarica il catalogo delle stelle'),
          subtitle: const Text('Per il planetario (serve internet).'),
          onTap: () {
            SkyDataLoader.shared.download();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Scarico il catalogo…')));
          },
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.text_snippet),
          title: const Text('Crediti e licenze'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreditsScreen())),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.delete_forever, color: GT.signal),
          title: const Text('Elimina punti, cronologia e percorsi'),
          subtitle: Text(deleted ? 'Dati eliminati.' : 'L\'operazione non si può annullare.'),
          onTap: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Eliminare tutto?'),
                content: const Text('Tutti i punti salvati, la cronologia e i percorsi.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Elimina')),
                ],
              ),
            );
            if (ok == true) {
              s.store.places.clear();
              s.store.log.clear();
              s.store.tracks.clear();
              await s.store.save();
              setState(() => deleted = true);
            }
          },
        ),
      ),
      const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'GeoTrek non ha account e non raccoglie dati personali. Posizioni, percorsi e cronologia restano sul dispositivo. La posizione e i dati di pressione, catalogo stellare, ISS e mappa lunare sono richiesti a servizi esterni (Open-Meteo, CelesTrak, NASA, jsDelivr/GitHub) solo quando usi quelle funzioni.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ),
    ]);
  }
}

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
        future: rootBundle.loadString('assets/dati/crediti.json'),
        builder: (context, snap) {
          final list = snap.data == null ? <dynamic>[] : jsonDecode(snap.data!) as List;
          return skyScaffold('Crediti e licenze', [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('GeoTrek usa materiali di altri autori. Grazie a chi li ha realizzati e resi disponibili. La citazione di un\'istituzione non significa che essa approvi GeoTrek.',
                  style: TextStyle(color: Colors.white60, fontSize: 12)),
            ),
            for (final c in list)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c['title'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(c['author'] as String),
                    const SizedBox(height: 4),
                    Text('Licenza: ${c['license']}', style: const TextStyle(color: GT.brass, fontSize: 12)),
                    if (c['url'] != null)
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse(c['url'] as String), mode: LaunchMode.externalApplication),
                        child: const Text('Apri la fonte'),
                      ),
                  ]),
                ),
              ),
          ]);
        },
      );
}
