import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/astro.dart';
import '../core/compass.dart';
import '../core/fmt.dart';
import '../core/planets.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';
import 'stars_screen.dart';

class _Obj {
  final String id, name;
  const _Obj(this.id, this.name);
}

Equ _equatorial(String id, double jd, StarData d) {
  if (id == 'sun') return sunEq(jd);
  if (id == 'moon') return moonEq(jd);
  for (final p in Planet.values) {
    if (p.name == id && p != Planet.earth) return planetEq(p, jd);
  }
  final s = d.stars.firstWhere((s) => s.id == id);
  return starPosition(s.ra, s.dec, jd);
}

String _dm(double v) {
  final a = v.abs();
  var d = a.floor();
  var mm = (a - d) * 60;
  if (mm >= 59.95) {
    d++;
    mm = 0;
  }
  return '${v < 0 ? '−' : ''}$d° ${mm.toStringAsFixed(1).padLeft(4, '0')}′';
}

/// Sestante con i sensori del dispositivo: guida verso l'astro e riduzione dell'osservazione.
/// Qui non c'è l'immagine della fotocamera: si punta il retro del dispositivo verso l'astro.
class SextantScreen extends StatefulWidget {
  const SextantScreen({super.key});
  @override
  State<SextantScreen> createState() => _SextantScreenState();
}

class _SextantScreenState extends State<SextantScreen> {
  final compass = Compass();
  StarData? data;
  String targetId = 'sun';
  double indexCorr = 0;
  final samples = <double>[];
  bool collecting = false;

  @override
  void initState() {
    super.initState();
    compass.start();
    compass.addListener(_tick);
    StarData.load().then((d) => mounted ? setState(() => data = d) : null);
  }

  void _tick() {
    if (!mounted) return;
    if (collecting && compass.cameraElevation != null) {
      samples.add(compass.cameraElevation!);
      if (samples.length >= 30) {
        collecting = false;
        _finish();
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    compass.removeListener(_tick);
    compass.dispose();
    super.dispose();
  }

  List<_Obj> get objects {
    final out = <_Obj>[const _Obj('sun', 'Sole'), const _Obj('moon', 'Luna')];
    for (final p in [Planet.venus, Planet.mars, Planet.jupiter, Planet.saturn, Planet.mercury]) {
      out.add(_Obj(p.name, p.italian));
    }
    if (data != null) {
      for (final s in (data!.stars.where((s) => s.mag <= 3.0).toList()..sort((a, b) => a.mag.compareTo(b.mag)))) {
        out.add(_Obj(s.id, s.name));
      }
    }
    return out;
  }

  String nameOf(String id) => objects.firstWhere((o) => o.id == id, orElse: () => _Obj(id, id)).name;

  void _finish() {
    final mean = samples.reduce((a, b) => a + b) / samples.length;
    final variance = samples.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) / samples.length;
    final place = AppScope.of(context).place;
    final now = DateTime.now();
    final jd = julianDate(now);
    final e = _equatorial(targetId, jd, data!);
    final h = horizontal(e.ra, e.dec, jd, place.lat, place.lon);
    final apparent = mean - indexCorr;
    final refr = apparent > -1 ? 1.02 / m.tan((apparent + 10.3 / (apparent + 5.11)) * rad) / 60 : 0.0;
    final par = (targetId == 'sun' ? 0.0024 : (targetId == 'moon' ? moonEq(jd).parallax : 0.0)) * m.cos(apparent * rad);
    final ho = apparent - refr + par;
    final hc = h.alt;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), shrinkWrap: true, children: [
          Text('Osservazione di ${nameOf(targetId)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          kv('Ora (UTC)', '${two(now.toUtc().hour)}:${two(now.toUtc().minute)}:${two(now.toUtc().second)}'),
          kv('Altezza misurata (Hs)', _dm(mean)),
          kv('Dispersione delle letture', '±${fnum(m.sqrt(variance) * 60, 1)}′'),
          kv('Correzione d\'orizzonte', '${fnum(-indexCorr * 60, 1)}′'),
          kv('Rifrazione', '${fnum(-refr * 60, 1)}′'),
          if (par > 0.001) kv('Parallasse', '+${fnum(par * 60, 1)}′'),
          kv('Altezza osservata (Ho)', _dm(ho)),
          const Divider(),
          kv('Altezza calcolata (Hc)', _dm(hc)),
          kv('Azimut dell\'astro', '${h.az.round()}° ${cardinal(h.az)}'),
          kv('Intercetta', '${fnum(((ho - hc) * 60).abs(), 0)} NM ${(ho - hc) >= 0 ? 'verso l\'astro' : 'in direzione opposta'}'),
          const SizedBox(height: 8),
          const Text(
            'Il sensore del dispositivo ha un\'incertezza di circa mezzo grado: ogni primo d\'arco vale un miglio nautico, quindi la precisione è di qualche decina di miglia. Il confronto usa la posizione della Home.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).place;
    final el = compass.cameraElevation;
    final az = compass.cameraAzimuth;
    final elv = el == null ? null : el - indexCorr;
    String guide = 'Attendere i sensori…';
    if (data != null && elv != null) {
      final jd = julianDate(DateTime.now());
      final e = _equatorial(targetId, jd, data!);
      final h = horizontal(e.ra, e.dec, jd, place.lat, place.lon);
      final alt = h.alt + refractionToApparent(h.alt);
      if (alt < -1) {
        guide = '${nameOf(targetId)} è sotto l\'orizzonte';
      } else if (az == null) {
        guide = 'Bussola non disponibile: ${nameOf(targetId)} è a ${h.az.round()}° ${cardinal(h.az)}, alto ${fnum(alt, 0)}°';
      } else {
        final dAz = wrap180(h.az - az), dAlt = alt - elv;
        guide = (dAz.abs() < 3 && dAlt.abs() < 3)
            ? '${nameOf(targetId)} inquadrato'
            : '${nameOf(targetId)}: ${dAz >= 0 ? 'ruota a destra' : 'ruota a sinistra'} di ${dAz.abs().round()}°, ${dAlt >= 0 ? 'alza' : 'abbassa'} di ${dAlt.abs().round()}°';
      }
    }
    return skyScaffold('Sestante', [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            const Text('Altezza del retro del dispositivo', style: TextStyle(color: Colors.white60, fontSize: 12)),
            Text(elv == null ? '–' : _dm(elv), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: GT.brass)),
            Text(az == null ? 'Direzione non disponibile' : 'Direzione ${az.round()}° ${cardinal(az)} (nord magnetico)', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 10),
            Text(guide, textAlign: TextAlign.center),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            value: objects.any((o) => o.id == targetId) ? targetId : 'sun',
            decoration: const InputDecoration(labelText: 'Astro'),
            items: [for (final o in objects) DropdownMenuItem(value: o.id, child: Text(o.name))],
            onChanged: (v) => setState(() => targetId = v ?? 'sun'),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          onPressed: el == null ? null : () => setState(() => indexCorr = el),
          icon: const Icon(Icons.horizontal_rule),
          label: const Text('Orizzonte (azzera)'),
        ),
        FilledButton.icon(
          onPressed: (el == null || collecting || data == null)
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  setState(() {
                    samples.clear();
                    collecting = true;
                  });
                },
          icon: const Icon(Icons.gps_fixed),
          label: Text(collecting ? 'Misuro…' : 'Misura'),
        ),
        if (indexCorr != 0)
          TextButton(onPressed: () => setState(() => indexCorr = 0), child: Text('Azzera correzione (${indexCorr >= 0 ? '+' : ''}${fnum(indexCorr, 1)}°)')),
      ]),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          'Non guardare mai il Sole direttamente. Appoggia il bordo del dispositivo sull\'orizzonte e tocca «Orizzonte» per tarare lo zero, poi punta il retro verso l\'astro tenendo il dispositivo fermo e tocca «Misura». Senza immagine della fotocamera: serve un\'osservazione a occhio, con il dispositivo allineato.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ),
    ]);
  }
}
