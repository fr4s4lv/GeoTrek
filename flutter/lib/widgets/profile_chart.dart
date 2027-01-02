import 'package:flutter/material.dart';
import '../core/geo.dart';
import '../core/theme.dart';
import '../core/track_stats.dart';

/// Profilo altimetrico: quota lungo il percorso, con lettura scorrendo il dito.
class ProfileChart extends StatefulWidget {
  final TrackStats stats;
  final ValueChanged<int?>? onScrub;
  const ProfileChart(this.stats, {super.key, this.onScrub});
  @override
  State<ProfileChart> createState() => _ProfileChartState();
}

class _ProfileChartState extends State<ProfileChart> {
  int? idx;

  void _at(double dx, double w) {
    final s = widget.stats;
    if (s.cum.length < 2 || s.distance <= 0) return;
    final target = ((dx - 44) / (w - 54)).clamp(0.0, 1.0) * s.distance;
    var lo = 0, hi = s.cum.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      s.cum[mid] < target ? lo = mid + 1 : hi = mid;
    }
    setState(() => idx = lo);
    widget.onScrub?.call(lo);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stats;
    if (s.cum.length < 2) return const SizedBox.shrink();
    String info() {
      final i = idx;
      if (i == null) return 'Scorri sul grafico per leggere quota e pendenza';
      var grade = 0.0;
      final j = i > 0 ? i - 1 : i, k = i < s.cum.length - 1 ? i + 1 : i;
      final d = s.cum[k] - s.cum[j];
      if (d > 5) grade = (s.ele[k] - s.ele[j]) / d * 100;
      return '${distText(s.cum[i])} · ${s.ele[i].round()} m · pendenza ${grade.toStringAsFixed(0)}%';
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(info(), style: const TextStyle(fontSize: 12, color: Colors.white70)),
      const SizedBox(height: 4),
      LayoutBuilder(
        builder: (c, box) => GestureDetector(
          onTapDown: (d) => _at(d.localPosition.dx, box.maxWidth),
          onHorizontalDragUpdate: (d) => _at(d.localPosition.dx, box.maxWidth),
          child: SizedBox(height: 150, width: double.infinity, child: CustomPaint(painter: _P(s, idx))),
        ),
      ),
    ]);
  }
}

class _P extends CustomPainter {
  final TrackStats s;
  final int? idx;
  _P(this.s, this.idx);
  @override
  void paint(Canvas canvas, Size size) {
    const l = 44.0, r = 10.0, t = 6.0, b = 18.0;
    final w = size.width - l - r, h = size.height - t - b;
    var lo = s.minAlt, hi = s.maxAlt;
    if (hi - lo < 20) {
      final mid = (hi + lo) / 2;
      lo = mid - 10;
      hi = mid + 10;
    }
    final pad = (hi - lo) * 0.08;
    lo -= pad;
    hi += pad;
    double x(double d) => l + d / s.distance * w;
    double y(double e) => t + (1 - (e - lo) / (hi - lo)) * h;
    final grid = Paint()..color = Colors.white12..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    void label(String txt, Offset o, {bool right = false}) {
      tp.text = TextSpan(text: txt, style: const TextStyle(fontSize: 10, color: Colors.white54));
      tp.layout();
      tp.paint(canvas, right ? Offset(o.dx - tp.width, o.dy) : o);
    }

    for (var i = 0; i <= 3; i++) {
      final e = lo + (hi - lo) * i / 3;
      canvas.drawLine(Offset(l, y(e)), Offset(l + w, y(e)), grid);
      label('${e.round()} m', Offset(l - 4, y(e) - 6), right: true);
    }
    for (var i = 0; i <= 4; i++) {
      final d = s.distance * i / 4;
      label(d >= 1000 ? '${(d / 1000).toStringAsFixed(1).replaceAll('.', ',')} km' : '${d.round()} m', Offset(x(d) - (i == 4 ? 30 : 0), size.height - 13));
    }
    final line = Path(), area = Path();
    for (var i = 0; i < s.cum.length; i++) {
      final o = Offset(x(s.cum[i]), y(s.ele[i]));
      if (i == 0) {
        line.moveTo(o.dx, o.dy);
        area.moveTo(o.dx, t + h);
        area.lineTo(o.dx, o.dy);
      } else {
        line.lineTo(o.dx, o.dy);
        area.lineTo(o.dx, o.dy);
      }
    }
    area.lineTo(x(s.cum.last), t + h);
    area.close();
    canvas.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [GT.brass.withOpacity(0.5), GT.brass.withOpacity(0.05)]).createShader(Rect.fromLTWH(l, t, w, h)));
    canvas.drawPath(line, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = GT.brass..strokeJoin = StrokeJoin.round);
    final i = idx;
    if (i != null && i < s.cum.length) {
      final o = Offset(x(s.cum[i]), y(s.ele[i]));
      canvas.drawLine(Offset(o.dx, t), Offset(o.dx, t + h), Paint()..color = Colors.white54);
      canvas.drawCircle(o, 5, Paint()..color = Colors.white);
      canvas.drawCircle(o, 3.5, Paint()..color = GT.signal);
    }
  }

  @override
  bool shouldRepaint(_P o) => true;
}
