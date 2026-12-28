import 'dart:math' as m;
import 'package:flutter/material.dart';
import '../core/theme.dart';

// ---------------------------------------------------------------- stili

enum CompassStyle { classic, marine, tactical, minimal, antique, aviation }

extension CompassStyleInfo on CompassStyle {
  String get title => const ['Classica', 'Marina', 'Tattica', 'Essenziale', 'Antica', 'Aeronautica'][index];
  String get subtitle => const [
        'Quadrante avorio e acciaio',
        'Rosa dei venti su blu notte',
        'Nera, con numeri luminosi',
        'Freccia e gradi, nient\'altro',
        'Pergamena con rosa dei venti a 16 punte',
        'Indicatore di prua con aeroplanino',
      ][index];
}

enum AltimeterStyle { classic, aviation, digital, arc, vintage, vertical }

extension AltimeterStyleInfo on AltimeterStyle {
  String get title => const ['Classico', 'Aeronautico', 'Digitale', 'Ad arco', 'Vintage', 'Verticale'][index];
  String get subtitle => const [
        'Due lancette: 1000 m e 100 m per giro',
        'Tre lancette e finestrella dei metri',
        'Cifre luminose con nastro verticale',
        'Arco da 0 a 5000 m',
        'Ottone e quadrante color crema',
        'Colonna da 0 a 5000 m con lettura grande',
      ][index];
}

// ------------------------------------------------------------ strumenti di disegno

const _deg = m.pi / 180;
const _signal = GT.signal;
const _brass = GT.brass;

Color _w(double v) => Color.fromRGBO((v * 255).round(), (v * 255).round(), (v * 255).round(), 1);
Color _rgb(double r, double g, double b) => Color.fromRGBO((r * 255).round(), (g * 255).round(), (b * 255).round(), 1);

class _Lbl {
  final String t;
  final double a;
  final Color c;
  final double s;
  const _Lbl(this.t, this.a, this.c, [this.s = 1]);
}

List<_Lbl> _cardinals(Color north, Color others, {bool inter = true}) {
  const names = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
  final out = <_Lbl>[];
  for (var i = 0; i < 8; i++) {
    final card = i % 2 == 0;
    if (!card && !inter) continue;
    out.add(_Lbl(names[i], i * 45.0, i == 0 ? north : others, card ? 1 : 0.58));
  }
  return out;
}

List<_Lbl> _degrees(int step, Color c, [double scale = 0.5]) => [
      for (var d = 0; d < 360; d += step)
        if (d % 45 != 0) _Lbl('$d', d.toDouble(), c, scale)
    ];

void _text(Canvas cv, String t, Offset o, double size, Color col,
    {FontWeight w = FontWeight.w500, String? family, bool italic = false, double rot = 0, bool mono = false}) {
  final tp = TextPainter(
    text: TextSpan(text: t, style: TextStyle(fontSize: size, color: col, fontWeight: w, fontFamily: mono ? 'monospace' : family, fontStyle: italic ? FontStyle.italic : FontStyle.normal, fontFeatures: const [FontFeature.tabularFigures()])),
    textDirection: TextDirection.ltr,
  )..layout();
  cv.save();
  cv.translate(o.dx, o.dy);
  if (rot != 0) cv.rotate(rot);
  tp.paint(cv, Offset(-tp.width / 2, -tp.height / 2));
  cv.restore();
}

void _labels(Canvas cv, Offset c, double r, List<_Lbl> ls, double rf, double fs, {String? family, FontWeight w = FontWeight.w700, bool upright = false}) {
  for (final l in ls) {
    final a = l.a * _deg;
    _text(cv, l.t, c + Offset(r * rf * m.sin(a), -r * rf * m.cos(a)), r * fs * l.s, l.c, w: w, family: family, rot: upright ? 0 : a);
  }
}

void _ticks(Canvas cv, Offset c, double r, double step, double len, Color col, double width) {
  final p = Paint()..color = col..strokeWidth = width..style = PaintingStyle.stroke;
  for (var a = 0.0; a < 359.999; a += step) {
    final dx = m.sin(a * _deg), dy = -m.cos(a * _deg);
    cv.drawLine(c + Offset(dx * r, dy * r), c + Offset(dx * r * (1 - len), dy * r * (1 - len)), p);
  }
}

Path _rose(Offset c, double r, int points, double inner) {
  final p = Path();
  final n = points * 2;
  for (var i = 0; i < n; i++) {
    final a = i * m.pi / points;
    final rr = i % 2 == 0 ? r : r * inner;
    final pt = Offset(c.dx + rr * m.sin(a), c.dy - rr * m.cos(a));
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

Path _hand(Offset c, double r, double length, double width, double tail, double angleDeg) {
  final p = Path()
    ..moveTo(c.dx, c.dy - r * length)
    ..lineTo(c.dx + r * width, c.dy + r * tail)
    ..lineTo(c.dx - r * width, c.dy + r * tail)
    ..close();
  return p.transform((Matrix4.identity()..translate(c.dx, c.dy)..rotateZ(angleDeg * _deg)..translate(-c.dx, -c.dy)).storage);
}

void _bezel(Canvas cv, Offset c, double r, Color light, Color dark) {
  cv.drawCircle(c, r, Paint()..shader = SweepGradient(colors: [light, dark, light, dark, light]).createShader(Rect.fromCircle(center: c, radius: r)));
}

void _glass(Canvas cv, Offset c, double r) {
  cv.drawCircle(
    c,
    r,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white.withOpacity(0.22), Colors.white.withOpacity(0), Colors.white.withOpacity(0), Colors.white.withOpacity(0.07)],
      ).createShader(Rect.fromCircle(center: c, radius: r)),
  );
}

void _cap(Canvas cv, Offset c, double size) {
  final r = size / 2;
  cv.drawCircle(c + Offset(0, size * 0.04), r, Paint()..color = Colors.black45..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
  cv.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(center: Alignment.topLeft, radius: 1.4, colors: [_w(0.96), _brass, _rgb(0.35, 0.25, 0.08)]).createShader(Rect.fromCircle(center: c, radius: r)),
  );
}

void _topMarker(Canvas cv, Offset c, double r, double size, double padTop, Color col) {
  final y = c.dy - r + padTop;
  cv.drawPath(
    Path()
      ..moveTo(c.dx - size / 2, y)
      ..lineTo(c.dx + size / 2, y)
      ..lineTo(c.dx, y + size)
      ..close(),
    Paint()..color = col,
  );
}

void _radial(Canvas cv, Offset c, double r, double endR, Color a, Color b) {
  cv.drawCircle(c, r, Paint()..shader = RadialGradient(colors: [a, b], radius: 1).createShader(Rect.fromCircle(center: c, radius: endR)));
}

void _shadow(Canvas cv, Offset c, double r) {
  cv.drawCircle(c + Offset(0, r * 0.04), r, Paint()..color = Colors.black.withOpacity(0.45)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06));
}

void _stroke(Canvas cv, Offset c, double r, Color col, double w) =>
    cv.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..color = col..strokeWidth = w);

void _ring(Canvas cv, Offset c, double outer, double w, Color col) => _stroke(cv, c, outer - w / 2, col, w);

// ---------------------------------------------------------------- bussola

class CompassPainter extends CustomPainter {
  final CompassStyle style;
  final double heading;
  CompassPainter(this.style, this.heading);

  @override
  void paint(Canvas cv, Size size) {
    final s = m.min(size.width, size.height);
    final c = Offset(size.width / 2, size.height / 2);
    final r = s / 2;
    final n = ((heading % 360) + 360) % 360;
    const card = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    final cardinal = card[((n + 22.5) ~/ 45) % 8];
    void rotated(void Function() f) {
      cv.save();
      cv.translate(c.dx, c.dy);
      cv.rotate(-heading * _deg);
      cv.translate(-c.dx, -c.dy);
      f();
      cv.restore();
    }

    switch (style) {
      case CompassStyle.classic:
        {
          final ink = _rgb(0.24, 0.15, 0.08), cr = r * 0.78;
          _shadow(cv, c, r);
          _bezel(cv, c, r, _w(0.96), _w(0.4));
          cv.drawCircle(c, r * 0.93, Paint()..color = _w(0.07));
          rotated(() {
            _radial(cv, c, cr, cr, _rgb(0.98, 0.94, 0.84), _rgb(0.80, 0.72, 0.54));
            final R = cr * 0.96;
            _ticks(cv, c, R, 5, 0.035, ink.withOpacity(0.7), 1);
            _ticks(cv, c, R, 15, 0.06, ink, 1.6);
            _ticks(cv, c, R, 30, 0.1, ink, 2.6);
            _labels(cv, c, cr, _degrees(30, ink.withOpacity(0.85)), 0.80, 0.15, family: 'serif');
            cv.drawPath(_rose(c, cr * 0.45, 4, 0.14), Paint()..color = ink.withOpacity(0.9));
            _labels(cv, c, cr, _cardinals(_signal, ink), 0.62, 0.2, family: 'serif');
          });
          _topMarker(cv, c, r, r * 0.1, r * 0.02, _signal);
          _cap(cv, c, r * 0.12);
          _glass(cv, c, r * 0.93);
        }
      case CompassStyle.marine:
        {
          final gold = _rgb(0.88, 0.72, 0.38), cr = r * 0.80;
          _shadow(cv, c, r);
          _bezel(cv, c, r, _rgb(0.96, 0.82, 0.48), _rgb(0.42, 0.30, 0.09));
          cv.drawCircle(c, r * 0.94, Paint()..color = Colors.black.withOpacity(0.65));
          rotated(() {
            _radial(cv, c, cr, cr, _rgb(0.09, 0.22, 0.36), _rgb(0.02, 0.06, 0.14));
            final R = cr * 0.98;
            _ticks(cv, c, R, 5, 0.04, gold.withOpacity(0.55), 1);
            _ticks(cv, c, R, 45, 0.09, gold, 2.6);
            final rr = cr * 0.66;
            cv.drawPath(_rose(c, rr, 4, 0.2), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [gold, _rgb(0.55, 0.38, 0.1)]).createShader(Rect.fromCircle(center: c, radius: rr)));
            cv.drawPath(_rose(c, cr * 0.45, 4, 0.22).transform((Matrix4.identity()..translate(c.dx, c.dy)..rotateZ(45 * _deg)..translate(-c.dx, -c.dy)).storage), Paint()..color = gold.withOpacity(0.45));
            _labels(cv, c, cr, _cardinals(_signal, _rgb(0.95, 0.9, 0.78)), 0.80, 0.17, family: 'serif');
          });
          _topMarker(cv, c, r, r * 0.1, r * 0.015, _signal);
          _cap(cv, c, r * 0.11);
          _glass(cv, c, r * 0.94);
        }
      case CompassStyle.tactical:
        {
          final lume = _rgb(0.62, 0.96, 0.55), cr = r * 0.88;
          _shadow(cv, c, r);
          cv.drawCircle(c, r, Paint()..color = _w(0.17));
          _ring(cv, c, r, r * 0.035, _w(0.34));
          cv.drawCircle(c, r * 0.94, Paint()..color = _w(0.02));
          rotated(() {
            final R = cr * 0.98;
            _ticks(cv, c, R, 2, 0.03, lume.withOpacity(0.45), 0.8);
            _ticks(cv, c, R, 10, 0.06, lume.withOpacity(0.85), 1.5);
            _ticks(cv, c, R, 30, 0.1, lume, 2.6);
            _labels(cv, c, cr, _degrees(30, lume.withOpacity(0.9)), 0.80, 0.15, w: FontWeight.w600);
            _labels(cv, c, cr, _cardinals(_signal, lume), 0.60, 0.21, w: FontWeight.w600);
          });
          final lp = Paint()..color = lume.withOpacity(0.16);
          cv.drawRect(Rect.fromCenter(center: c, width: 1, height: cr * 1.5), lp);
          cv.drawRect(Rect.fromCenter(center: c, width: cr * 1.5, height: 1), lp);
          cv.drawCircle(c, r * 0.28, Paint()..color = _w(0.04));
          _stroke(cv, c, r * 0.28, lume.withOpacity(0.5), 1.5);
          _text(cv, '${n.round() % 360}°', c + Offset(0, -r * 0.05), r * 0.2, lume, w: FontWeight.w600);
          _text(cv, cardinal, c + Offset(0, r * 0.12), r * 0.1, lume.withOpacity(0.7));
          _topMarker(cv, c, r, r * 0.1, r * 0.01, Colors.white);
          _glass(cv, c, r * 0.94);
        }
      case CompassStyle.minimal:
        {
          cv.drawCircle(c, r, Paint()..color = _w(0.11));
          _stroke(cv, c, r - 0.75, Colors.white.withOpacity(0.12), 1.5);
          rotated(() {
            final R = r * 0.94;
            _ticks(cv, c, R, 15, 0.04, Colors.white.withOpacity(0.3), 1.5);
            _ticks(cv, c, R, 90, 0.08, Colors.white.withOpacity(0.9), 3);
            _labels(cv, c, r, _cardinals(_signal, Colors.white, inter: false), 0.76, 0.14, w: FontWeight.w600, upright: true);
            cv.drawPath(_hand(c, r, 0.64, 0.075, 0, 0), Paint()..color = _signal);
            cv.drawPath(_hand(c, r, 0.64, 0.045, 0, 180), Paint()..color = Colors.white.withOpacity(0.5));
          });
          cv.drawCircle(c, r * 0.31, Paint()..color = _w(0.11));
          _text(cv, '${n.round() % 360}°', c + Offset(0, -r * 0.05), r * 0.24, Colors.white, w: FontWeight.w300);
          _text(cv, cardinal, c + Offset(0, r * 0.16), r * 0.11, Colors.white.withOpacity(0.6));
          _topMarker(cv, c, r, r * 0.09, r * 0.005, _signal);
        }
      case CompassStyle.antique:
        {
          final ink = _rgb(0.30, 0.17, 0.08), red = _rgb(0.62, 0.12, 0.10), cr = r * 0.82;
          _shadow(cv, c, r);
          _bezel(cv, c, r, _rgb(0.80, 0.55, 0.30), _rgb(0.32, 0.18, 0.08));
          cv.drawCircle(c, r * 0.94, Paint()..color = _rgb(0.22, 0.12, 0.05));
          rotated(() {
            _radial(cv, c, cr, cr, _rgb(0.96, 0.90, 0.74), _rgb(0.78, 0.64, 0.40));
            _stroke(cv, c, cr * 0.98 - 0.75, ink.withOpacity(0.8), 1.5);
            _stroke(cv, c, cr * 0.86 - 0.5, ink.withOpacity(0.5), 1);
            final R = cr * 0.98;
            _ticks(cv, c, R, 5, 0.04, ink.withOpacity(0.6), 0.8);
            _ticks(cv, c, R, 30, 0.1, ink, 2);
            cv.drawPath(_rose(c, cr * 0.72, 8, 0.3), Paint()..color = ink.withOpacity(0.35));
            cv.drawPath(_rose(c, cr * 0.8, 4, 0.16), Paint()..color = ink.withOpacity(0.85));
            cv.drawPath(_rose(c, cr * 0.56, 4, 0.2).transform((Matrix4.identity()..translate(c.dx, c.dy)..rotateZ(45 * _deg)..translate(-c.dx, -c.dy)).storage), Paint()..color = red.withOpacity(0.9));
            _labels(cv, c, cr, _cardinals(red, ink), 0.84, 0.16, family: 'serif');
            _text(cv, '\u269C', c + Offset(0, -cr * 0.58), cr * 0.2, red);
          });
          _topMarker(cv, c, r, r * 0.1, r * 0.015, red);
          _cap(cv, c, r * 0.1);
          _glass(cv, c, r * 0.94);
        }
      case CompassStyle.aviation:
        {
          const white = Color(0xFFF2F2F2);
          final amber = _rgb(1.0, 0.62, 0.1), cr = r * 0.9;
          _shadow(cv, c, r);
          cv.drawCircle(c, r, Paint()..color = _w(0.16));
          _ring(cv, c, r, r * 0.04, _w(0.4));
          cv.drawCircle(c, r * 0.93, Paint()..color = _w(0.03));
          final lbls = <_Lbl>[];
          for (var i = 0; i < 36; i += 3) {
            final d = i * 10;
            var t = '$i';
            if (d == 0) t = 'N';
            if (d == 90) t = 'E';
            if (d == 180) t = 'S';
            if (d == 270) t = 'O';
            lbls.add(_Lbl(t, d.toDouble(), d == 0 ? amber : white, t.length == 1 ? 1.15 : 1.0));
          }
          rotated(() {
            final R = cr * 0.98;
            _ticks(cv, c, R, 5, 0.04, white.withOpacity(0.8), 1.2);
            _ticks(cv, c, R, 10, 0.075, white, 1.8);
            _labels(cv, c, cr, lbls, 0.72, 0.15, w: FontWeight.w600);
          });
          final wp = Paint()..color = white;
          void cap(double w, double h, double dy) => cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, dy), width: w, height: h), Radius.circular(m.min(w, h) / 2)), wp);
          cap(r * 0.07, r * 0.62, 0);
          cap(r * 0.5, r * 0.07, -r * 0.06);
          cap(r * 0.2, r * 0.05, r * 0.25);
          cv.drawRect(Rect.fromLTWH(c.dx - 1.5, c.dy - r + r * 0.07, 3, r * 0.16), Paint()..color = amber);
          _text(cv, '${n.round() % 360}°', c + Offset(0, r * 0.52), r * 0.11, amber, w: FontWeight.w600);
          _glass(cv, c, r * 0.93);
        }
    }
  }

  @override
  bool shouldRepaint(CompassPainter o) => o.heading != heading || o.style != style;
}

// --------------------------------------------------------------- altimetro

class AltimeterPainter extends CustomPainter {
  final AltimeterStyle style;
  final double altitude;
  AltimeterPainter(this.style, this.altitude);

  List<_Lbl> _numbers(Color col) => [for (var i = 0; i < 10; i++) _Lbl('$i', i * 36.0, col)];

  @override
  void paint(Canvas cv, Size size) {
    final s = m.min(size.width, size.height);
    final c = Offset(size.width / 2, size.height / 2);
    final r = s / 2;
    final alt = altitude;
    switch (style) {
      case AltimeterStyle.classic:
        _shadow(cv, c, r);
        _bezel(cv, c, r, _w(0.95), _w(0.38));
        _radial(cv, c, r * 0.93, r, _w(0.17), _w(0.03));
        _ticks(cv, c, r * 0.9, 3.6, 0.035, Colors.white.withOpacity(0.4), 0.8);
        _ticks(cv, c, r * 0.9, 36, 0.09, Colors.white, 2.4);
        _labels(cv, c, r, _numbers(Colors.white), 0.68, 0.2, upright: true);
        _text(cv, 'm', c + Offset(0, r * 0.36), r * 0.13, _brass);
        cv.drawPath(_hand(c, r, 0.5, 0.07, 0.1, alt / 1000 * 360), Paint()..color = Colors.white);
        cv.drawPath(_hand(c, r, 0.8, 0.03, 0.18, alt / 100 * 360), Paint()..color = _brass);
        _cap(cv, c, r * 0.12);
        _glass(cv, c, r * 0.93);
      case AltimeterStyle.aviation:
        {
          final amber = _rgb(1.0, 0.62, 0.1);
          _shadow(cv, c, r);
          cv.drawCircle(c, r, Paint()..color = _w(0.16));
          _ring(cv, c, r, r * 0.05, _w(0.42));
          cv.drawCircle(c, r * 0.93, Paint()..color = _w(0.03));
          _ticks(cv, c, r * 0.9, 3.6, 0.03, Colors.white.withOpacity(0.5), 0.8);
          _ticks(cv, c, r * 0.9, 36, 0.085, Colors.white, 2.2);
          _labels(cv, c, r, _numbers(Colors.white), 0.70, 0.2, upright: true, w: FontWeight.w600);
          final txt = '${alt.round()}';
          final wr = RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, -r * 0.28), width: r * (0.2 + 0.095 * txt.length), height: r * 0.2), const Radius.circular(3));
          cv.drawRRect(wr, Paint()..color = Colors.black);
          cv.drawRRect(wr, Paint()..style = PaintingStyle.stroke..color = Colors.white.withOpacity(0.5));
          _text(cv, txt, c + Offset(0, -r * 0.28), r * 0.13, Colors.white, w: FontWeight.w600, mono: true);
          _text(cv, 'ALT m', c + Offset(0, r * 0.3), r * 0.09, _brass);
          // triangolo 10 000 m
          cv.save();
          cv.translate(c.dx, c.dy);
          cv.rotate(alt / 10000 * 360 * _deg);
          final ty = -r * 0.8;
          cv.drawPath(Path()..moveTo(-r * 0.06, ty - r * 0.06)..lineTo(r * 0.06, ty - r * 0.06)..lineTo(0, ty + r * 0.06)..close(), Paint()..color = Colors.white);
          cv.restore();
          cv.drawPath(_hand(c, r, 0.5, 0.07, 0.1, alt / 1000 * 360), Paint()..color = Colors.white);
          cv.drawPath(_hand(c, r, 0.82, 0.035, 0.18, alt / 100 * 360), Paint()..color = amber);
          _cap(cv, c, r * 0.12);
          _glass(cv, c, r * 0.93);
        }
      case AltimeterStyle.digital:
        {
          final lume = _rgb(0.55, 0.95, 0.5);
          final outer = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s, height: s), Radius.circular(r * 0.28));
          cv.drawRRect(outer.shift(Offset(0, r * 0.04)), Paint()..color = Colors.black.withOpacity(0.45)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06));
          cv.drawRRect(outer, Paint()..color = _w(0.16));
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s - r * 0.12, height: s - r * 0.12), Radius.circular(r * 0.24)), Paint()..color = _w(0.02));
          final pad = r * 0.12 + r * 0.0;
          final area = Rect.fromLTWH(c.dx - r + pad, c.dy - r + pad, s - 2 * pad, s - 2 * pad);
          cv.save();
          cv.clipRRect(RRect.fromRectAndRadius(area, Radius.circular(r * 0.12)));
          final ppm = area.height / 100;
          final first = (alt / 10).floorToDouble();
          for (var i = -6; i < 7; i++) {
            final v = (first + i) * 10;
            final y = area.top + area.height / 2 - (v - alt) * ppm;
            final x = area.left + area.width * 0.9;
            cv.drawRect(Rect.fromCenter(center: Offset(x, y), width: area.width * 0.16, height: 1.5), Paint()..color = lume.withOpacity(0.8));
            _text(cv, '${v.toInt()}', Offset(x - r * 0.2 - area.width * 0.06, y), r * 0.11, lume.withOpacity(0.6), mono: true);
          }
          cv.restore();
          _text(cv, '${alt.round()}', c + Offset(0, -r * 0.05), r * 0.5, lume, w: FontWeight.w600, mono: true);
          _text(cv, 'metri', c + Offset(0, r * 0.3), r * 0.12, lume.withOpacity(0.7));
          cv.drawRect(Rect.fromLTWH(c.dx - r + r * 0.12, c.dy - 1, s - r * 0.24, 2), Paint()..color = _signal.withOpacity(0.9));
        }
      case AltimeterStyle.arc:
        {
          final f = (alt / 5000).clamp(0.0, 1.0);
          cv.drawCircle(c + Offset(0, r * 0.04), r, Paint()..color = Colors.black.withOpacity(0.45)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06));
          cv.drawCircle(c, r, Paint()..color = _w(0.08));
          final rr = r - r * 0.16 - r * 0.07;
          final rect = Rect.fromCircle(center: c, radius: rr);
          const start = 135 * _deg, sweep = 270 * _deg;
          final track = Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.14..strokeCap = StrokeCap.round..color = Colors.white.withOpacity(0.12);
          cv.drawArc(rect, start, sweep, false, track);
          if (f > 0) {
            final fill = Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * 0.14
              ..strokeCap = StrokeCap.round
              ..shader = SweepGradient(startAngle: start, endAngle: start + sweep, colors: [_rgb(0.3, 0.8, 0.5), _brass, _signal]).createShader(rect);
            cv.drawArc(rect, start, sweep * f, false, fill);
          }
          for (var i = 0; i < 6; i++) {
            final a = (135 + 270 * i / 5) * _deg;
            _text(cv, '$i', c + Offset(r * 0.56 * m.cos(a), r * 0.56 * m.sin(a)), r * 0.11, Colors.white.withOpacity(0.7));
          }
          _text(cv, '${alt.round()}', c + Offset(0, -r * 0.03), r * 0.4, Colors.white, w: FontWeight.w600);
          _text(cv, 'metri (0-5 km)', c + Offset(0, r * 0.27), r * 0.09, _brass);
        }
      case AltimeterStyle.vintage:
        {
          final ink = _rgb(0.24, 0.15, 0.08), red = _rgb(0.62, 0.14, 0.10);
          _shadow(cv, c, r);
          _bezel(cv, c, r, _rgb(0.96, 0.82, 0.48), _rgb(0.42, 0.30, 0.09));
          _radial(cv, c, r * 0.93, r, _rgb(0.98, 0.94, 0.84), _rgb(0.80, 0.72, 0.54));
          _ticks(cv, c, r * 0.9, 3.6, 0.035, ink.withOpacity(0.6), 0.8);
          _ticks(cv, c, r * 0.9, 36, 0.09, ink, 2.4);
          _labels(cv, c, r, _numbers(ink), 0.68, 0.2, family: 'serif', upright: true);
          _text(cv, 'ALTIMETRO', c + Offset(0, -r * 0.3), r * 0.1, ink.withOpacity(0.85), family: 'serif');
          _text(cv, 'metri', c + Offset(0, r * 0.36), r * 0.12, ink.withOpacity(0.85), family: 'serif', italic: true);
          cv.drawPath(_hand(c, r, 0.5, 0.07, 0.1, alt / 1000 * 360), Paint()..color = ink);
          cv.drawPath(_hand(c, r, 0.8, 0.03, 0.18, alt / 100 * 360), Paint()..color = red);
          _cap(cv, c, r * 0.12);
          _glass(cv, c, r * 0.93);
        }
      case AltimeterStyle.vertical:
        {
          final f = (alt / 5000).clamp(0.0, 1.0);
          final box = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s, height: s), Radius.circular(r * 0.22));
          cv.drawRRect(box.shift(Offset(0, r * 0.04)), Paint()..color = Colors.black.withOpacity(0.45)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06));
          cv.drawRRect(box, Paint()..color = _w(0.12));
          cv.drawRRect(box, Paint()..style = PaintingStyle.stroke..color = Colors.white.withOpacity(0.18)..strokeWidth = 1.5);
          final h = r * 1.6, bw = r * 0.2;
          final left = c.dx - r + r * 0.28, top = c.dy - h / 2;
          final track = RRect.fromRectAndRadius(Rect.fromLTWH(left, top, bw, h), Radius.circular(bw / 2));
          cv.drawRRect(track, Paint()..color = Colors.white.withOpacity(0.12));
          final filled = m.max(bw, h * f);
          final fr = RRect.fromRectAndRadius(Rect.fromLTWH(left, top + h - filled, bw, filled), Radius.circular(bw / 2));
          cv.drawRRect(fr, Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [_rgb(0.3, 0.8, 0.5), _brass, _signal]).createShader(Rect.fromLTWH(left, top, bw, h)));
          for (var i = 0; i < 11; i++) {
            final major = i % 2 == 0;
            final y = top + h * (1 - i / 10);
            final x0 = left + bw + r * 0.04;
            cv.drawRect(Rect.fromLTWH(x0, y - 0.75, major ? r * 0.16 : r * 0.09, 1.5), Paint()..color = Colors.white.withOpacity(major ? 0.85 : 0.4));
            if (major) _text(cv, '${i ~/ 2}', Offset(x0 + r * 0.16 + r * 0.09, y), r * 0.1, Colors.white.withOpacity(0.7));
          }
          final tx = left + bw + r * 0.04 + r * 0.4 + r * 0.12;
          void left_(String t, double dy, double size, Color col, FontWeight w) {
            final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontSize: size, color: col, fontWeight: w)), textDirection: TextDirection.ltr)..layout(maxWidth: c.dx + r - tx - r * 0.1);
            tp.paint(cv, Offset(tx, c.dy + dy - tp.height / 2));
          }
          left_('${alt.round()}', -r * 0.1, r * 0.3, Colors.white, FontWeight.w600);
          left_('metri s.l.m.', r * 0.16, r * 0.1, _brass, FontWeight.w400);
          left_('scala 0–5 km', r * 0.34, r * 0.08, Colors.white.withOpacity(0.5), FontWeight.w400);
        }
    }
  }

  @override
  bool shouldRepaint(AltimeterPainter o) => o.altitude != altitude || o.style != style;
}
