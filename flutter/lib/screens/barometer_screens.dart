import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../core/fmt.dart';
import '../core/pressure.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';

class _Dial extends CustomPainter {
  final double hpa;
  _Dial(this.hpa);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1E2C26));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = GT.brass);
    const lo = 950.0, hi = 1050.0;
    const start = 0.75 * m.pi, sweep = 1.5 * m.pi;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var v = 950; v <= 1050; v += 5) {
      final a = start + sweep * (v - lo) / (hi - lo);
      final major = v % 25 == 0;
      final p1 = c + Offset(m.cos(a), m.sin(a)) * (r - 6);
      final p2 = c + Offset(m.cos(a), m.sin(a)) * (r - (major ? 22 : 14));
      canvas.drawLine(p1, p2, Paint()..color = major ? GT.paper : Colors.white38..strokeWidth = major ? 2 : 1);
      if (major) {
        tp.text = TextSpan(text: '$v', style: const TextStyle(color: GT.paper, fontSize: 12));
        tp.layout();
        tp.paint(canvas, c + Offset(m.cos(a), m.sin(a)) * (r - 38) - Offset(tp.width / 2, tp.height / 2));
      }
    }
    final a = start + sweep * ((hpa.clamp(lo, hi)) - lo) / (hi - lo);
    canvas.drawLine(c, c + Offset(m.cos(a), m.sin(a)) * (r - 26), Paint()..color = GT.signal..strokeWidth = 4..strokeCap = StrokeCap.round);
    canvas.drawCircle(c, 8, Paint()..color = GT.brass);
  }

  @override
  bool shouldRepaint(_Dial o) => o.hpa != hpa;
}

class _Graph extends CustomPainter {
  final List<double> v;
  final int nowIndex;
  _Graph(this.v, this.nowIndex);
  @override
  void paint(Canvas canvas, Size size) {
    final ok = v.where((e) => !e.isNaN).toList();
    if (ok.length < 2) return;
    var lo = ok.reduce(m.min), hi = ok.reduce(m.max);
    if (hi - lo < 4) {
      final mid = (hi + lo) / 2;
      lo = mid - 2;
      hi = mid + 2;
    }
    final p = Path();
    Offset pt(int i) => Offset(size.width * i / (v.length - 1), size.height - (v[i] - lo) / (hi - lo) * size.height);
    var first = true;
    for (var i = 0; i < v.length; i++) {
      if (v[i].isNaN) continue;
      final o = pt(i);
      first ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      first = false;
    }
    canvas.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = GT.brass);
    if (nowIndex >= 0 && nowIndex < v.length) {
      final o = pt(nowIndex);
      canvas.drawLine(Offset(o.dx, 0), Offset(o.dx, size.height), Paint()..color = Colors.white30);
      canvas.drawCircle(o, 5, Paint()..color = GT.signal);
    }
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final e in [(hi, 0.0), (lo, size.height - 14)]) {
      tp.text = TextSpan(text: e.$1.toStringAsFixed(0), style: const TextStyle(color: Colors.white54, fontSize: 11));
      tp.layout();
      tp.paint(canvas, Offset(2, e.$2));
    }
  }

  @override
  bool shouldRepaint(_Graph o) => true;
}

class BarometerScreen extends StatefulWidget {
  const BarometerScreen({super.key});
  @override
  State<BarometerScreen> createState() => _BarometerScreenState();
}

class _BarometerScreenState extends State<BarometerScreen> {
  bool useSensor = true;
  int unit = 0;
  double? sensorHpa;
  final history = <double>[];
  StreamSubscription? sub;
  PressureSeries? web;
  bool loading = false;
  bool sensorWorks = true;

  @override
  void initState() {
    super.initState();
    _listen();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadWeb());
  }

  void _listen() {
    Timer(const Duration(seconds: 3), () {
      if (mounted && sensorHpa == null) {
        setState(() {
          sensorWorks = false;
          useSensor = false;
        });
      }
    });
    sub = barometerEventStream(samplingPeriod: const Duration(seconds: 1)).listen((e) {
      if (!mounted) return;
      setState(() {
        sensorWorks = true;
        sensorHpa = e.pressure;
        history.add(e.pressure);
        if (history.length > 300) history.removeAt(0);
      });
    }, onError: (_) {
      if (mounted) setState(() => sensorWorks = false);
    });
  }

  Future<void> _loadWeb() async {
    final p = AppScope.of(context).place;
    setState(() => loading = true);
    final r = await fetchPressure(p.lat, p.lon);
    if (mounted) {
      setState(() {
        web = r;
        loading = false;
      });
    }
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = pressureUnits[unit];
    final value = useSensor ? sensorHpa : (web == null ? null : web!.surface ?? web!.hpa[web!.nowIndex]);
    return skyScaffold('Barometro', [
      Center(
        child: SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: const Text('Sensore'), enabled: sensorWorks),
            const ButtonSegment(value: false, label: Text('Da internet')),
          ],
          selected: {useSensor && sensorWorks},
          onSelectionChanged: (s) => setState(() => useSensor = s.first),
        ),
      ),
      if (!sensorWorks)
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Questo dispositivo non ha un barometro: i dati arrivano da internet (Open-Meteo, per la tua posizione).', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ),
      const SizedBox(height: 8),
      Center(child: SizedBox(width: 300, height: 300, child: CustomPaint(painter: _Dial(value ?? 1013)))),
      Center(
        child: Text(value == null ? (loading ? 'Carico…' : '–') : '${u.format(value)} ${u.symbol}',
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: GT.brass)),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
        for (var i = 0; i < pressureUnits.length; i++)
          ChoiceChip(label: Text(pressureUnits[i].symbol), selected: i == unit, onSelected: (_) => setState(() => unit = i)),
      ]),
      Builder(builder: (_) {
        final a = web == null ? null : dropAlert(web!.change(3));
        if (a == null) return const SizedBox.shrink();
        return Card(
          color: (a.severe ? GT.signal : const Color(0xFFB8860B)).withOpacity(0.28),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.warning_amber_rounded, color: a.severe ? GT.signal : const Color(0xFFFFB020)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(a.text, style: const TextStyle(fontSize: 13, height: 1.35)),
              ])),
            ]),
          ),
        );
      }),
      const SizedBox(height: 12),
      if (useSensor && sensorWorks)
        infoCard('Ultimi minuti (sensore)', [
          SizedBox(height: 110, child: CustomPaint(size: Size.infinite, painter: _Graph(history, history.length - 1))),
        ])
      else if (web != null)
        infoCard('Ultime 48 ore e prossime 24 (pressione al livello del mare)', [
          SizedBox(height: 130, child: CustomPaint(size: Size.infinite, painter: _Graph(web!.hpa, web!.nowIndex))),
          kv('Variazione nelle ultime 3 ore', web!.change(3) == null ? '–' : '${fnum(web!.change(3)!, 1)} hPa'),
          kv('Pressione ridotta al mare', '${fnum(web!.hpa[web!.nowIndex], 1)} hPa'),
        ]),
      const SizedBox(height: 8),
      TextButton.icon(onPressed: _loadWeb, icon: const Icon(Icons.refresh), label: const Text('Aggiorna i dati da internet')),
    ]);
  }
}

class WeatherOutlookScreen extends StatefulWidget {
  const WeatherOutlookScreen({super.key});
  @override
  State<WeatherOutlookScreen> createState() => _WeatherOutlookScreenState();
}

class _WeatherOutlookScreenState extends State<WeatherOutlookScreen> {
  PressureSeries? s;
  bool done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = AppScope.of(context).place;
      final r = await fetchPressure(p.lat, p.lon);
      if (mounted) {
        setState(() {
          s = r;
          done = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    if (!done) return skyScaffold('Previsione dal barometro', [const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))]);
    if (s == null) {
      return skyScaffold('Previsione dal barometro', [const Padding(padding: EdgeInsets.all(16), child: Text('Dati non disponibili: serve una connessione a internet.'))]);
    }
    final ch3 = s!.change(3);
    final o = outlook(ch3, s!.hpa[s!.nowIndex]);
    final next = s!.nowIndex + 6 < s!.hpa.length ? s!.hpa[s!.nowIndex + 6] - s!.hpa[s!.nowIndex] : null;
    return skyScaffold('Previsione dal barometro', [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: GT.brass)),
            const SizedBox(height: 6),
            Text(o.text, style: const TextStyle(height: 1.4)),
          ]),
        ),
      ),
      if (dropAlert(ch3) != null) ...[
        Card(
          color: (dropAlert(ch3)!.severe ? GT.signal : const Color(0xFFB8860B)).withOpacity(0.28),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(dropAlert(ch3)!.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(dropAlert(ch3)!.text, style: const TextStyle(fontSize: 13, height: 1.35)),
            ]),
          ),
        ),
      ],
      const SizedBox(height: 12),
      infoCard('Andamento a ${p.name}', [
        SizedBox(height: 130, child: CustomPaint(size: Size.infinite, painter: _Graph(s!.hpa, s!.nowIndex))),
        kv('Pressione al livello del mare', '${fnum(s!.hpa[s!.nowIndex], 1)} hPa'),
        kv('Variazione nelle ultime 3 ore', ch3 == null ? '–' : '${fnum(ch3, 1)} hPa'),
        kv('Variazione prevista nelle prossime 6 ore', next == null ? '–' : '${fnum(next, 1)} hPa'),
      ]),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('Stima basata sulla tendenza della pressione (modello Open-Meteo): è indicativa, non sostituisce un bollettino meteorologico.', style: TextStyle(color: Colors.white54, fontSize: 12)),
      ),
    ]);
  }
}
