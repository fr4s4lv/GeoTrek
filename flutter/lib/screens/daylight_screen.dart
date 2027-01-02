import 'dart:async';
import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';

/// Luce del giorno: alba, ora dorata, ora blu, tramonto e crepuscoli, con il tempo che manca.
class DaylightScreen extends StatefulWidget {
  const DaylightScreen({super.key});
  @override
  State<DaylightScreen> createState() => _DaylightScreenState();
}

class _Ev {
  final DateTime t;
  final String label;
  final IconData icon;
  _Ev(this.t, this.label, this.icon);
}

class _DaylightScreenState extends State<DaylightScreen> {
  Timer? timer;
  DateTime date = DateTime.now();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final now = DateTime.now();
    final day = DateTime(date.year, date.month, date.day);
    RiseSet rs(double h) => riseSet(sunEq, day, p.lat, p.lon, h);
    final sun = rs(sunThreshold), golden = rs(6), low = rs(-4), blue = rs(-8), civil = rs(-6), nautical = rs(-12), astro = rs(-18);
    final evs = <_Ev>[];
    void add(DateTime? t, String l, IconData i) {
      if (t != null) evs.add(_Ev(t, l, i));
    }

    add(astro.rise, 'Inizio crepuscolo astronomico', Icons.nights_stay);
    add(nautical.rise, 'Inizio crepuscolo nautico', Icons.nights_stay);
    add(blue.rise, 'Ora blu del mattino (inizio)', Icons.water_drop);
    add(low.rise, 'Ora dorata del mattino (inizio)', Icons.wb_twilight);
    add(sun.rise, 'Alba', Icons.wb_sunny_outlined);
    add(golden.rise, 'Fine ora dorata del mattino', Icons.wb_twilight);
    add(sun.transit, 'Mezzogiorno solare', Icons.wb_sunny);
    add(golden.set, 'Ora dorata della sera (inizio)', Icons.wb_twilight);
    add(sun.set, 'Tramonto', Icons.wb_twilight);
    add(low.set, 'Ora blu della sera (inizio)', Icons.water_drop);
    add(blue.set, 'Fine ora blu', Icons.water_drop);
    add(nautical.set, 'Fine crepuscolo nautico', Icons.nights_stay);
    add(astro.set, 'Fine crepuscolo astronomico', Icons.nights_stay);
    evs.sort((a, b) => a.t.compareTo(b.t));

    final isToday = day.year == now.year && day.month == now.month && day.day == now.day;
    _Ev? next;
    if (isToday) {
      for (final e in evs) {
        if (e.t.isAfter(now)) {
          next = e;
          break;
        }
      }
    }
    String left(Duration d) => d.inHours > 0 ? '${d.inHours} h ${two(d.inMinutes % 60)} min' : '${d.inMinutes} min';
    final sunset = sun.set;
    return skyScaffold('Luce del giorno', [
      Card(
        child: Row(children: [
          IconButton(onPressed: () => setState(() => date = date.subtract(const Duration(days: 1))), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: TextButton(
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(1900), lastDate: DateTime(2200));
                if (d != null) setState(() => date = d);
              },
              child: Text(isToday ? 'Oggi · ${p.name}' : '${date.day}/${date.month}/${date.year}', style: const TextStyle(fontSize: 16)),
            ),
          ),
          IconButton(onPressed: () => setState(() => date = date.add(const Duration(days: 1))), icon: const Icon(Icons.chevron_right)),
        ]),
      ),
      const SizedBox(height: 12),
      if (isToday && sunset != null && sun.rise != null)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                now.isBefore(sun.rise!)
                    ? 'L\'alba è tra ${left(sun.rise!.difference(now))}'
                    : now.isBefore(sunset)
                        ? 'Al tramonto mancano ${left(sunset.difference(now))}'
                        : 'Il Sole è tramontato da ${left(now.difference(sunset))}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              if (next != null) Text('Prossimo: ${next.label} alle ${hm(next.t)} (tra ${left(next.t.difference(now))})', style: const TextStyle(color: Colors.white70)),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      Card(child: Padding(padding: const EdgeInsets.all(12), child: SizedBox(height: 70, child: CustomPaint(size: Size.infinite, painter: _Bar(day, p.lat, p.lon, isToday ? now : null))))),
      const SizedBox(height: 12),
      infoCard('Momenti della giornata', [
        for (final e in evs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Icon(e.icon, size: 18, color: isToday && e.t.isBefore(now) ? Colors.white30 : GT.brass),
              const SizedBox(width: 10),
              Expanded(child: Text(e.label, style: TextStyle(color: isToday && e.t.isBefore(now) ? Colors.white38 : Colors.white))),
              Text(hm(e.t), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        if (evs.isEmpty) const Text('Alle latitudini polari in questa data il Sole non tramonta o non sorge.'),
      ]),
      const SizedBox(height: 8),
      const Text('Ora dorata: Sole tra −4° e +6° sull\'orizzonte. Ora blu: tra −4° e −8°. Gli orari sono quelli del luogo scelto, nel fuso del dispositivo.',
          style: TextStyle(fontSize: 11, color: Colors.white54)),
    ]);
  }
}

/// Barra delle 24 ore colorata secondo l'altezza del Sole.
class _Bar extends CustomPainter {
  final DateTime day;
  final double lat, lon;
  final DateTime? now;
  _Bar(this.day, this.lat, this.lon, this.now);

  Color _col(double alt) {
    if (alt > 6) return const Color(0xFF7CC4F0);
    if (alt > -4) return const Color(0xFFF2B04A);
    if (alt > -8) return const Color(0xFF4A62B8);
    if (alt > -18) return const Color(0xFF1F2A5C);
    return const Color(0xFF0B1030);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const n = 288;
    final w = size.width / n;
    for (var i = 0; i < n; i++) {
      final t = DateTime(day.year, day.month, day.day, 0, i * 5);
      final jd = julianDate(t);
      final s = sunEq(jd);
      final h = horizontal(s.ra, s.dec, jd, lat, lon);
      canvas.drawRect(Rect.fromLTWH(i * w, 8, w + 0.6, size.height - 28), Paint()..color = _col(h.alt));
    }
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final hh in [0, 6, 12, 18, 24]) {
      tp.text = TextSpan(text: '$hh', style: const TextStyle(fontSize: 10, color: Colors.white54));
      tp.layout();
      tp.paint(canvas, Offset((hh / 24 * size.width - tp.width / 2).clamp(0, size.width - tp.width), size.height - 14));
    }
    final n0 = now;
    if (n0 != null) {
      final x = (n0.hour * 60 + n0.minute) / 1440 * size.width;
      canvas.drawLine(Offset(x, 2), Offset(x, size.height - 20), Paint()..color = Colors.white..strokeWidth = 2);
      canvas.drawCircle(Offset(x, 4), 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Bar o) => true;
}
