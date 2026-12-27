import 'package:flutter/material.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'places_screens.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.caps, s.place]),
      builder: (context, _) {
        final p = s.place;
        return Scaffold(
          appBar: AppBar(title: const Text('GeoTrek'), actions: [
            IconButton(
              tooltip: 'Impostazioni',
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ]),
          body: Container(
            decoration: GT.background,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Posizione', style: TextStyle(color: Colors.white60)),
                        const SizedBox(height: 6),
                        Text(p.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                        Text('${p.lat.toStringAsFixed(5)}°, ${p.lon.toStringAsFixed(5)}°',
                            style: const TextStyle(color: GT.brass, fontSize: 16)),
                        if (p.fixed && !p.manual)
                          Text('Quota ${p.alt.round()} m${p.accuracy == null ? '' : ' · precisione ±${p.accuracy!.round()} m'}',
                              style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, children: [
                          FilledButton.tonalIcon(
                            onPressed: p.useDevice,
                            icon: const Icon(Icons.my_location),
                            label: const Text('Usa la posizione del dispositivo'),
                          ),
                          FilledButton.icon(
                            onPressed: () => savePlaceDialog(context),
                            icon: const Icon(Icons.add_location_alt),
                            label: const Text('Salva posizione'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => recordLog(context),
                            icon: const Icon(Icons.history),
                            label: const Text('Registra'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _editManual(context, p),
                            icon: const Icon(Icons.edit_location_alt),
                            label: const Text('Inserisci a mano'),
                          ),
                        ]),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Sensori di questo dispositivo', style: TextStyle(color: Colors.white60)),
                        const SizedBox(height: 8),
                        if (!s.caps.ready) const LinearProgressIndicator(),
                        if (s.caps.ready) ...[
                          _line('Accelerometro', s.caps.accelerometer),
                          _line('Giroscopio', s.caps.gyroscope),
                          _line('Bussola (magnetometro)', s.caps.magnetometer),
                          _line('Barometro', s.caps.barometer),
                          _line('Posizione (GPS o rete)', s.caps.gps),
                          const SizedBox(height: 8),
                          const Text(
                            'Gli strumenti che richiedono un sensore assente restano nella scheda Strumenti, ma disattivati.',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _line(String t, bool ok) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(ok ? Icons.check_circle : Icons.remove_circle_outline, size: 18, color: ok ? GT.teal : Colors.white38),
          const SizedBox(width: 8),
          Text(t),
          const Spacer(),
          Text(ok ? 'disponibile' : 'assente', style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ]),
      );

  Future<void> _editManual(BuildContext context, dynamic p) async {
    final la = TextEditingController(text: p.lat.toStringAsFixed(5));
    final lo = TextEditingController(text: p.lon.toStringAsFixed(5));
    final nm = TextEditingController(text: p.manual ? p.name : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Posizione a mano'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nm, decoration: const InputDecoration(labelText: 'Nome del luogo')),
          TextField(controller: la, decoration: const InputDecoration(labelText: 'Latitudine (es. 41,9028)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true)),
          TextField(controller: lo, decoration: const InputDecoration(labelText: 'Longitudine (es. 12,4964)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salva')),
        ],
      ),
    );
    if (ok != true) return;
    final a = double.tryParse(la.text.replaceAll(',', '.'));
    final b = double.tryParse(lo.text.replaceAll(',', '.'));
    if (a == null || b == null || a.abs() > 90 || b.abs() > 180) return;
    await p.setManual(a, b, nm.text.trim().isEmpty ? 'Posizione scelta' : nm.text.trim());
  }
}
