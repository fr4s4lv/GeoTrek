import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/compass.dart';
import '../core/fmt.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';

class SundialScreen extends StatefulWidget {
  const SundialScreen({super.key});
  @override
  State<SundialScreen> createState() => _SundialScreenState();
}

class _SundialScreenState extends State<SundialScreen> {
  final compass = Compass();
  Timer? timer;
  bool rotate = true;

  @override
  void initState() {
    super.initState();
    compass.start();
    compass.addListener(() => mounted ? setState(() {}) : null);
    timer = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    timer?.cancel();
    compass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final now = DateTime.now();
    final jd = julianDate(now);
    final s = sunEq(jd);
    final h = horizontal(s.ra, s.dec, jd, p.lat, p.lon);
    final up = h.alt > 0.5;
    final ratio = up ? m.min(6.0, 1 / m.tan(h.alt * rad)) : 0.0;
    final turn = (rotate && compass.heading != null) ? compass.heading! : 0.0;
    final noon = riseSet(sunEq, now, p.lat, p.lon, sunThreshold).transit;
    return skyScaffold('Meridiana', [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            SizedBox(height: 300, width: double.infinity, child: CustomPaint(painter: _DialPainter(h.az, h.alt, ratio, turn, up))),
            if (up) ...[
              Text('Il Sole è a ${h.az.round()}° (${cardinal(h.az)}), alto ${fnum(h.alt, 1)}°'),
              Text('L\'ombra di un bastone verticale è lunga ${fnum(ratio, 1)} volte il bastone e punta verso ${cardinal(h.az + 180)}.',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ] else
              const Text('Il Sole è sotto l\'orizzonte: la meridiana funziona solo di giorno.', style: TextStyle(color: Colors.white60)),
            if (rotate && compass.heading == null) const Text('Bussola non disponibile: il Nord è in alto.', style: TextStyle(color: Colors.white54, fontSize: 11)),
          ]),
        ),
      ),
      SwitchListTile(title: const Text('Ruota il quadrante con la bussola'), value: rotate, onChanged: (v) => setState(() => rotate = v)),
      infoCard('Mezzogiorno solare', [
        Text(noon == null ? 'Il Sole non culmina sopra l\'orizzonte oggi.' : hm(noon), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600)),
        const Text('A quest\'ora l\'ombra è la più corta e indica il nord geografico (sud nell\'emisfero sud).', style: TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
      const SizedBox(height: 12),
      infoCard('Orientarsi senza bussola', const [
        Text('Metodo dell\'ombra', style: TextStyle(fontWeight: FontWeight.w600)),
        Text('Pianta un bastone verticale e segna la punta dell\'ombra. Aspetta 15 minuti e segna di nuovo: la linea tra i due segni va da Ovest (il primo) a Est (il secondo). Il Nord è a sinistra guardando verso Est.', style: TextStyle(color: Colors.white70, fontSize: 12)),
        SizedBox(height: 8),
        Text('Con l\'orologio (emisfero nord)', style: TextStyle(fontWeight: FontWeight.w600)),
        Text('Tieni l\'orologio piano e punta la lancetta delle ore verso il Sole. A metà strada tra la lancetta e le 12 c\'è il Sud. Con l\'ora legale usa le 13 al posto delle 12.', style: TextStyle(color: Colors.white70, fontSize: 12)),
        SizedBox(height: 8),
        Text('Con l\'orologio (emisfero sud)', style: TextStyle(fontWeight: FontWeight.w600)),
        Text('Punta le 12 verso il Sole: a metà strada tra le 12 e la lancetta delle ore c\'è il Nord.', style: TextStyle(color: Colors.white70, fontSize: 12)),
      ]),
    ]);
  }
}

class _DialPainter extends CustomPainter {
  final double az, alt, ratio, turn;
  final bool up;
  _DialPainter(this.az, this.alt, this.ratio, this.turn, this.up);

  Offset pt(Offset c, double r, double deg) {
    final a = deg * m.pi / 180;
    return Offset(c.dx + r * m.sin(a), c.dy - r * m.cos(a));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = m.min(size.width, size.height) / 2 - 18;
    canvas.drawCircle(c, r, Paint()..color = Colors.white.withOpacity(0.05));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = GT.brass.withOpacity(0.7));
    for (var k = 0; k < 24; k++) {
      final d = k * 15.0 - turn;
      final long = k % 6 == 0;
      canvas.drawLine(pt(c, r, d), pt(c, r - (long ? 14 : 7), d), Paint()..strokeWidth = long ? 2 : 1..color = Colors.white.withOpacity(long ? 0.7 : 0.35));
    }
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final e in [('N', 0.0), ('E', 90.0), ('S', 180.0), ('O', 270.0)]) {
      tp.text = TextSpan(text: e.$1, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: e.$1 == 'N' ? GT.signal : Colors.white));
      tp.layout();
      final o = pt(c, r + 4, e.$2 - turn);
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
    if (up) {
      final sun = pt(c, r * 0.82, az - turn);
      canvas.drawLine(c, sun, Paint()..color = GT.brass.withOpacity(0.4));
      canvas.drawCircle(sun, 11, Paint()..color = GT.brass);
      final len = m.min(r * 0.95, r * 0.25 * ratio);
      canvas.drawLine(c, pt(c, len, az + 180 - turn), Paint()..color = Colors.white.withOpacity(0.9)..strokeWidth = 5..strokeCap = StrokeCap.round);
    }
    canvas.drawCircle(c, 6, Paint()..color = GT.signal);
  }

  @override
  bool shouldRepaint(_DialPainter o) => true;
}
