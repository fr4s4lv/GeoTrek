import 'dart:math' as m;
import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/moon.dart';
import '../core/scope.dart';
import 'sky_common.dart';

class MoonPhasePainter extends CustomPainter {
  final double elongation;
  MoonPhasePainter(this.elongation);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(size.width / 2, size.height / 2);
    final lit = Paint()..color = const Color(0xFFEDE6D0);
    final dark = Paint()..color = const Color(0xFF1B2330);
    canvas.drawCircle(c, r, dark);
    // k = fase: 0 nuova … 0,5 primo quarto … 1 piena … 1,5 ultimo quarto
    final k = elongation / 180;
    final waxing = elongation < 180;
    final f = waxing ? k : 2 - k; // 0..1 illuminazione crescente, poi calante
    final term = m.cos(f * m.pi); // 1 nuova, 0 quarto, -1 piena (posizione del terminatore)
    final path = Path();
    // semicerchio illuminato: destra se crescente (emisfero nord), sinistra se calante
    final sign = waxing ? 1.0 : -1.0;
    path.moveTo(c.dx, c.dy - r);
    path.arcToPoint(Offset(c.dx, c.dy + r), radius: Radius.circular(r), clockwise: waxing);
    // terminatore: semiellisse con semiasse orizzontale r*|term|
    final rx = r * term.abs();
    final towardLit = term > 0 ? !waxing : waxing; // curva verso il lato illuminato o opposto
    path.arcToPoint(Offset(c.dx, c.dy - r), radius: Radius.elliptical(rx, r), clockwise: towardLit == waxing ? waxing : !waxing);
    canvas.drawPath(path, lit);
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..color = Colors.white24);
    if (sign == 0) return;
  }

  @override
  bool shouldRepaint(MoonPhasePainter o) => o.elongation != elongation;
}

class MoonScreen extends StatelessWidget {
  const MoonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final now = DateTime.now();
    final st = moonState(now);
    final jd = julianDate(now);
    final e = moonEq(jd);
    final h = horizontal(e.ra, e.dec, jd, p.lat, p.lon);
    final rs = riseSet(moonEq, now, p.lat, p.lon, moonThreshold);
    final phases = upcomingPhases(now);
    return skyScaffold('Luna', [
      Center(
        child: SizedBox(width: 200, height: 200, child: CustomPaint(painter: MoonPhasePainter(st.elongation))),
      ),
      const SizedBox(height: 12),
      Center(child: Text(st.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600))),
      const SizedBox(height: 12),
      infoCard('Adesso', [
        kv('Illuminazione', '${num(st.illumination * 100, 0)} %'),
        kv('Età', '${num(st.ageDays)} giorni'),
        kv('Distanza', '${num(st.distanceKm, 0)} km'),
        kv('Diametro apparente', '${num(st.angularDiameter)}′'),
        kv('Altezza', deg(h.alt + refractionToApparent(h.alt))),
        kv('Azimut', '${deg(h.az)} ${cardinal(h.az)}'),
      ]),
      const SizedBox(height: 12),
      infoCard('Oggi a ${p.name}', [
        kv('Sorge', hm(rs.rise)),
        kv('Culmina', hm(rs.transit)),
        kv('Tramonta', hm(rs.set)),
      ]),
      const SizedBox(height: 12),
      infoCard('Prossime fasi', [
        for (final f in phases) kv(f.name, '${f.date.day}/${two(f.date.month)}  ${hm(f.date)}'),
      ]),
    ]);
  }
}
