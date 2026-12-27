import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/scope.dart';
import 'sky_common.dart';

class SunScreen extends StatefulWidget {
  const SunScreen({super.key});
  @override
  State<SunScreen> createState() => _SunScreenState();
}

class _SunScreenState extends State<SunScreen> {
  DateTime date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final now = DateTime.now();
    final jd = julianDate(now);
    final s = sunEq(jd);
    final h = horizontal(s.ra, s.dec, jd, p.lat, p.lon);
    final apparent = h.alt + refractionToApparent(h.alt);
    final rs = riseSet(sunEq, date, p.lat, p.lon, sunThreshold);
    final civil = riseSet(sunEq, date, p.lat, p.lon, -6);
    final nautical = riseSet(sunEq, date, p.lat, p.lon, -12);
    final astro = riseSet(sunEq, date, p.lat, p.lon, -18);
    Duration? dayLen;
    if (rs.rise != null && rs.set != null) dayLen = rs.set!.difference(rs.rise!);
    return skyScaffold('Sole', [
      infoCard('Adesso a ${p.name}', [
        kv('Altezza', deg(apparent)),
        kv('Azimut', '${deg(h.az)} ${cardinal(h.az)}'),
        kv('Ascensione retta', '${fnum(s.ra / 15, 2)} h'),
        kv('Declinazione', deg(s.dec, 2)),
        kv(apparent > 0 ? 'Il Sole è' : 'Il Sole è', apparent > 0 ? 'sopra l\'orizzonte' : 'sotto l\'orizzonte'),
      ]),
      const SizedBox(height: 12),
      Card(
        child: Row(children: [
          IconButton(onPressed: () => setState(() => date = date.subtract(const Duration(days: 1))), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: TextButton(
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(1900), lastDate: DateTime(2200));
                if (d != null) setState(() => date = d);
              },
              child: Text('${date.day}/${date.month}/${date.year}', style: const TextStyle(fontSize: 16)),
            ),
          ),
          IconButton(onPressed: () => setState(() => date = date.add(const Duration(days: 1))), icon: const Icon(Icons.chevron_right)),
        ]),
      ),
      const SizedBox(height: 12),
      infoCard('Giorno scelto', [
        kv('Alba', hm(rs.rise)),
        kv('Culminazione', hm(rs.transit)),
        kv('Tramonto', hm(rs.set)),
        kv('Durata del giorno', dayLen == null ? (rs.maxAltitude > sunThreshold ? 'Sole di mezzanotte' : 'Notte polare') : duration(dayLen)),
        kv('Altezza massima', deg(rs.maxAltitude)),
      ]),
      const SizedBox(height: 12),
      infoCard('Crepuscoli', [
        kv('Civile (mattina / sera)', '${hm(civil.rise)} / ${hm(civil.set)}'),
        kv('Nautico', '${hm(nautical.rise)} / ${hm(nautical.set)}'),
        kv('Astronomico', '${hm(astro.rise)} / ${hm(astro.set)}'),
      ]),
    ]);
  }
}
