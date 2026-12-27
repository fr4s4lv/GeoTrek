import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../core/fmt.dart';
import '../core/theme.dart';
import 'sky_common.dart';

/// Inclinazioni (gradi) ricavate dall'accelerometro: [rollio, beccheggio].
List<double> tilt(double x, double y, double z) {
  final roll = m.atan2(x, m.sqrt(y * y + z * z)) * 180 / m.pi;
  final pitch = m.atan2(y, m.sqrt(x * x + z * z)) * 180 / m.pi;
  return [roll, pitch];
}

class _AccelBuilder extends StatefulWidget {
  final Widget Function(BuildContext, AccelerometerEvent?) builder;
  const _AccelBuilder(this.builder);
  @override
  State<_AccelBuilder> createState() => _AccelBuilderState();
}

class _AccelBuilderState extends State<_AccelBuilder> {
  StreamSubscription? sub;
  AccelerometerEvent? ev;
  double sx = 0, sy = 0, sz = 9.8;

  @override
  void initState() {
    super.initState();
    sub = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
      // filtro passa-basso per stabilizzare la bolla
      sx += (e.x - sx) * 0.25;
      sy += (e.y - sy) * 0.25;
      sz += (e.z - sz) * 0.25;
      if (mounted) setState(() => ev = AccelerometerEvent(sx, sy, sz, DateTime.now()));
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, ev);
}

class LevelScreen extends StatelessWidget {
  const LevelScreen({super.key});
  @override
  Widget build(BuildContext context) => _AccelBuilder((context, e) {
        final t = e == null ? [0.0, 0.0] : tilt(e.x, e.y, e.z);
        final level = t[0].abs() < 0.5 && t[1].abs() < 0.5;
        return skyScaffold('Livella', [
          Center(child: SizedBox(width: 280, height: 280, child: CustomPaint(painter: _BubblePainter(t[0], t[1], level)))),
          const SizedBox(height: 12),
          Center(
            child: Text(level ? 'In bolla' : 'Inclinazione ${fnum(t[0].abs() > t[1].abs() ? t[0].abs() : t[1].abs())}°',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: level ? GT.teal : GT.paper)),
          ),
          const SizedBox(height: 12),
          infoCard('Angoli', [kv('Destra / sinistra', deg(t[0])), kv('Avanti / indietro', deg(t[1]))]),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Appoggia il dispositivo in piano sulla superficie da controllare.', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
        ]);
      });
}

class _BubblePainter extends CustomPainter {
  final double roll, pitch;
  final bool level;
  _BubblePainter(this.roll, this.pitch, this.level);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1E2C26));
    final ring = Paint()..style = PaintingStyle.stroke..color = GT.brass..strokeWidth = 2;
    canvas.drawCircle(c, r - 1, ring);
    canvas.drawCircle(c, r * 0.5, ring..strokeWidth = 1..color = Colors.white24);
    canvas.drawCircle(c, r * 0.12, ring);
    canvas.drawLine(c - Offset(r, 0), c + Offset(r, 0), Paint()..color = Colors.white12);
    canvas.drawLine(c - Offset(0, r), c + Offset(0, r), Paint()..color = Colors.white12);
    // 10° = bordo del cerchio
    var dx = -roll / 10 * (r * 0.85);
    var dy = pitch / 10 * (r * 0.85);
    final d = m.sqrt(dx * dx + dy * dy);
    if (d > r * 0.85) {
      dx *= r * 0.85 / d;
      dy *= r * 0.85 / d;
    }
    canvas.drawCircle(c + Offset(dx, dy), r * 0.1, Paint()..color = (level ? GT.teal : GT.brass).withOpacity(0.9));
  }

  @override
  bool shouldRepaint(_BubblePainter o) => true;
}

class InclinometerScreen extends StatelessWidget {
  const InclinometerScreen({super.key});
  @override
  Widget build(BuildContext context) => _AccelBuilder((context, e) {
        final t = e == null ? [0.0, 0.0] : tilt(e.x, e.y, e.z);
        final slope = m.tan(t[1].abs() * m.pi / 180) * 100;
        return skyScaffold('Inclinometro', [
          Center(child: Text('${fnum(t[1].abs())}°', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w700, color: GT.brass))),
          Center(child: Text('pendenza ${fnum(slope, 0)} %', style: const TextStyle(fontSize: 18))),
          const SizedBox(height: 16),
          infoCard('Angoli', [
            kv('Beccheggio (avanti / indietro)', deg(t[1])),
            kv('Rollio (destra / sinistra)', deg(t[0])),
          ]),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Appoggia un lato lungo del dispositivo sul pendio o sull\'oggetto da misurare.', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
        ]);
      });
}

class _Trace extends CustomPainter {
  final List<List<double>> data; // 3 serie
  final double range;
  _Trace(this.data, this.range);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), Paint()..color = Colors.white24);
    const cols = [Color(0xFFE5604D), Color(0xFF6BBF73), Color(0xFF5B9BE0)];
    for (var s = 0; s < 3; s++) {
      final v = data[s];
      if (v.length < 2) continue;
      final p = Path();
      for (var i = 0; i < v.length; i++) {
        final x = size.width * i / (v.length - 1);
        final y = size.height / 2 - (v[i] / range).clamp(-1.0, 1.0) * size.height / 2;
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      canvas.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = cols[s]);
    }
  }

  @override
  bool shouldRepaint(_Trace o) => true;
}

class MotionScreen extends StatefulWidget {
  const MotionScreen({super.key});
  @override
  State<MotionScreen> createState() => _MotionScreenState();
}

class _MotionScreenState extends State<MotionScreen> {
  static const n = 150;
  final acc = List.generate(3, (_) => <double>[]);
  final gyr = List.generate(3, (_) => <double>[]);
  StreamSubscription? a, g;

  void _push(List<List<double>> s, List<double> v) {
    for (var i = 0; i < 3; i++) {
      s[i].add(v[i]);
      if (s[i].length > n) s[i].removeAt(0);
    }
  }

  @override
  void initState() {
    super.initState();
    a = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
      _push(acc, [e.x, e.y, e.z]);
      if (mounted) setState(() {});
    }, onError: (_) {});
    g = gyroscopeEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
      _push(gyr, [e.x, e.y, e.z]);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    a?.cancel();
    g?.cancel();
    super.dispose();
  }

  String _last(List<List<double>> s) => s[0].isEmpty ? '–' : 'X ${fnum(s[0].last, 2)}   Y ${fnum(s[1].last, 2)}   Z ${fnum(s[2].last, 2)}';

  @override
  Widget build(BuildContext context) {
    final mag = acc[0].isEmpty ? 0.0 : m.sqrt(acc[0].last * acc[0].last + acc[1].last * acc[1].last + acc[2].last * acc[2].last);
    return skyScaffold('Accelerometro e giroscopio', [
      infoCard('Accelerometro (m/s²) — X rosso, Y verde, Z blu', [
        SizedBox(height: 130, child: CustomPaint(size: Size.infinite, painter: _Trace(acc, 20))),
        const SizedBox(height: 8),
        Text(_last(acc), style: const TextStyle(fontFamily: 'monospace')),
        kv('Modulo', '${fnum(mag, 2)} m/s²  (${fnum(mag / 9.80665, 2)} g)'),
      ]),
      const SizedBox(height: 12),
      infoCard('Giroscopio (rad/s)', [
        SizedBox(height: 130, child: CustomPaint(size: Size.infinite, painter: _Trace(gyr, 6))),
        const SizedBox(height: 8),
        Text(_last(gyr), style: const TextStyle(fontFamily: 'monospace')),
      ]),
    ]);
  }
}
