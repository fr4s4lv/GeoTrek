import 'dart:math' as m;
import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/moon.dart';
import '../core/scope.dart';
import 'sky_common.dart';
import 'moon_map_screen.dart';
import 'moon_globe_screen.dart';

class MoonPhasePainter extends CustomPainter {
  final double elongation;
  final bool flip; // emisfero sud: il disco appare capovolto
  MoonPhasePainter(this.elongation, {this.flip = false});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(size.width / 2, size.height / 2);
    final lit = Paint()..color = const Color(0xFFEDE6D0);
    final dark = Paint()..color = const Color(0xFF1B2330);
    final circle = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    if (flip) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawRect(circle, dark);
    final waxing = elongation < 180;
    // mezzo disco illuminato: a destra se crescente, a sinistra se calante
    canvas.drawRect(
      waxing ? Rect.fromLTRB(c.dx, c.dy - r, c.dx + r, c.dy + r) : Rect.fromLTRB(c.dx - r, c.dy - r, c.dx, c.dy + r),
      lit,
    );
    // terminatore: ellisse con semiasse r*|cos(fase)|
    final phase = (waxing ? elongation : 360 - elongation) / 180 * m.pi; // 0 nuova … pi piena
    final term = m.cos(phase); // >0 = spicchio (ellisse scura), <0 = gibbosa (ellisse chiara)
    final rx = r * term.abs();
    canvas.drawOval(Rect.fromCenter(center: c, width: rx * 2, height: r * 2), term > 0 ? dark : lit);
    canvas.restore();
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..color = Colors.white24);
  }

  @override
  bool shouldRepaint(MoonPhasePainter o) => o.elongation != elongation || o.flip != flip;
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
        child: GestureDetector(
          onLongPress: () => Navigator.of(context).push(MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(title: Text('${st.name} · ${(st.illumination * 100).round()}%')),
              body: InteractiveViewer(
                minScale: 0.8,
                maxScale: 6,
                child: Center(child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: MoonPhasePainter(st.elongation, flip: p.lat < 0)))),
              ),
            ),
          )),
          child: SizedBox(width: 200, height: 200, child: CustomPaint(painter: MoonPhasePainter(st.elongation, flip: p.lat < 0))),
        ),
      ),
      const Center(child: Text('Tieni premuto sulla Luna per ingrandirla', style: TextStyle(color: Colors.white38, fontSize: 11))),
      const SizedBox(height: 12),
      Center(child: Text(st.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600))),
      const SizedBox(height: 12),
      infoCard('Adesso', [
        kv('Illuminazione', '${fnum(st.illumination * 100, 0)} %'),
        kv('Età', '${fnum(st.ageDays)} giorni'),
        kv('Distanza', '${fnum(st.distanceKm, 0)} km'),
        kv('Diametro apparente', '${fnum(st.angularDiameter)}′'),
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
      FilledButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MoonMapScreen())),
        icon: const Icon(Icons.map),
        label: const Text('Mappa lunare e crateri'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MoonGlobeScreen())),
        icon: const Icon(Icons.public),
        label: const Text('Globo lunare (3D)'),
      ),
      const SizedBox(height: 12),
      infoCard('Prossime fasi', [
        for (final f in phases) kv(f.name, '${f.date.day}/${two(f.date.month)}  ${hm(f.date)}'),
      ]),
    ]);
  }
}
