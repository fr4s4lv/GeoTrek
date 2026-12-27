import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/planets.dart';
import '../core/scope.dart';
import 'sky_common.dart';

class PlanetsScreen extends StatelessWidget {
  const PlanetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final now = DateTime.now();
    final jd = julianDate(now);
    return skyScaffold('Pianeti', [
      for (final pl in Planet.values)
        Builder(builder: (context) {
          final pos = pl == Planet.earth ? null : planetPosition(pl, jd);
          final h = pos == null ? null : horizontal(pos.ra, pos.dec, jd, p.lat, p.lon);
          return Card(
            child: ListTile(
              leading: Text(pl.glyph, style: const TextStyle(fontSize: 28)),
              title: Text(pl.italian),
              subtitle: pos == null
                  ? const Text('Il nostro pianeta')
                  : Text('mag ${fnum(pos.magnitude)} · ${fnum(pos.distanceAU, 2)} UA · '
                      '${h!.alt > 0 ? 'sopra l\'orizzonte (${deg(h.alt, 0)} ${cardinal(h.az)})' : 'sotto l\'orizzonte'}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanetDetail(planet: pl))),
            ),
          );
        }),
    ]);
  }
}

class PlanetDetail extends StatelessWidget {
  final Planet planet;
  const PlanetDetail({super.key, required this.planet});

  Future<Map<String, dynamic>> _text() async {
    final j = jsonDecode(await rootBundle.loadString('assets/dati/pianeti.json')) as Map<String, dynamic>;
    return j[planet.name] as Map<String, dynamic>;
  }

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).place;
    final now = DateTime.now();
    final jd = julianDate(now);
    final pos = planet == Planet.earth ? null : planetPosition(planet, jd);
    final h = pos == null ? null : horizontal(pos.ra, pos.dec, jd, place.lat, place.lon);
    final rs = pos == null ? null : riseSet((j) => planetEq(planet, j), now, place.lat, place.lon, -0.567);
    return FutureBuilder<Map<String, dynamic>>(
      future: _text(),
      builder: (context, snap) {
        final t = snap.data;
        return skyScaffold(planet.italian, [
          if (t != null) ...[
            Text(t['tagline'] as String, style: const TextStyle(fontSize: 18, fontStyle: FontStyle.italic)),
            const SizedBox(height: 12),
          ],
          if (pos != null) ...[
            infoCard('Adesso a ${place.name}', [
              kv('Altezza', deg(h!.alt)),
              kv('Azimut', '${deg(h.az)} ${cardinal(h.az)}'),
              kv('Magnitudine', fnum(pos.magnitude)),
              kv('Distanza dalla Terra', '${fnum(pos.distanceAU, 3)} UA'),
              kv('Distanza dal Sole', '${fnum(pos.sunDistanceAU, 3)} UA'),
              kv('Elongazione', '${deg(pos.elongation.abs())} ${pos.elongation >= 0 ? 'a est' : 'a ovest'} del Sole'),
              kv('Fase illuminata', '${fnum(pos.illumination * 100, 0)} %'),
              kv('Diametro apparente', '${fnum(pos.angularDiameter)}″'),
              kv('Sorge / culmina / tramonta', '${hm(rs!.rise)} / ${hm(rs.transit)} / ${hm(rs.set)}'),
            ]),
            const SizedBox(height: 12),
          ],
          if (t != null) ...[
            infoCard('Descrizione', [Text(t['description'] as String, style: const TextStyle(height: 1.45))]),
            const SizedBox(height: 12),
            infoCard('Storia', [Text(t['history'] as String, style: const TextStyle(height: 1.45))]),
            const SizedBox(height: 12),
            infoCard('Dati', [for (final f in t['facts'] as List) kv((f as List)[0] as String, f[1] as String)]),
          ] else
            const Center(child: CircularProgressIndicator()),
        ]);
      },
    );
  }
}
