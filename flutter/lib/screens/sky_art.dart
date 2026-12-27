import 'dart:math' as m;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../core/art.dart';
import '../core/sky_data.dart';

/// Modalità delle immagini: 0 spente, 1 al puntamento, 2 tutte.
Matrix4 _mat(double a, double b, double c, double d, double tx, double ty) =>
    Matrix4(a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1);

/// Disegna le tavole del catalogo (stile 0: atlante; stile 1: Hevelius ancorato alle stelle).
void drawSkyArt(Canvas canvas, Size size, ArtData data, SkySnapshot snap,
    {required int mode, required int style, required double opacity, required Offset? Function(double ra, double dec) project}) {
  if (mode == 0) return;
  final focus = size.center(Offset.zero);
  final maxDim = m.max(size.width, size.height);
  final items = <({ui.Image img, Matrix4 t, double reach, double w, double d, Rect rect})>[];

  void consider(String file, Matrix4? t, Rect src, double a, double b, double c, double d, Offset center) {
    if (t == null) return;
    final reach = m.max(m.sqrt(a * a + b * b), m.sqrt(c * c + d * d));
    final dist = (center - focus).distance;
    if (reach <= 40 || reach >= 2.5 * maxDim || dist >= 1.6 * maxDim) return;
    if (!(Offset.zero & size).inflate(reach).contains(center)) return;
    var w = 1.0;
    if (mode == 2) {
      final sz = m.min(1.0, m.max(0.25, 0.9 * maxDim / reach));
      final centre = 0.4 + 0.6 * m.max(0.0, 1 - dist / (0.8 * maxDim));
      w = sz * centre;
    } else {
      final r = 0.55 * reach;
      if (dist >= r) return;
      final x = 1 - dist / r;
      w = x * x * (3 - 2 * x);
    }
    final img = ArtCache.shared.get(file);
    if (img == null) return;
    items.add((img: img, t: t, reach: reach, w: w, d: dist, rect: src));
  }

  if (style == 0) {
    for (final p in data.plates) {
      const step = 2.0;
      final cosDec = m.max(0.2, m.cos(p.dec * m.pi / 180));
      final p0 = project(p.ra, p.dec);
      final pn = project(p.ra, m.min(89.0, p.dec + step));
      final pe = project(p.ra + step / cosDec, p.dec);
      if (p0 == null || pn == null || pe == null) continue;
      final nx = (pn.dx - p0.dx) / step, ny = (pn.dy - p0.dy) / step;
      final ex = (pe.dx - p0.dx) / step, ey = (pe.dy - p0.dy) / step;
      final w = p.widthDeg, h = p.widthDeg * p.aspect;
      final phi = p.rotation * m.pi / 180, cs = m.cos(phi), sn = m.sin(phi);
      final u0 = -0.5 * w * cs + 0.5 * h * sn;
      final v0 = -0.5 * w * sn - 0.5 * h * cs;
      final a = -(ex * w * cs + nx * w * sn), b = -(ey * w * cs + ny * w * sn);
      final c = ex * h * sn - nx * h * cs, d = ey * h * sn - ny * h * cs;
      final tx = p0.dx - (ex * u0 + nx * v0), ty = p0.dy - (ey * u0 + ny * v0);
      final center = Offset(a * 0.5 + c * 0.5 + tx, b * 0.5 + d * 0.5 + ty);
      consider(p.file, _mat(a, b, c, d, tx, ty), const Rect.fromLTWH(0, 0, 1, 1), a, b, c, d, center);
    }
  } else {
    for (final p in data.hevelius) {
      final src = <(double, double)>[];
      final dst = <Offset>[];
      var ok = true;
      for (final an in p.anchors) {
        final sp = snap.hip[an.$3];
        if (sp == null) {
          ok = false;
          break;
        }
        final o = project(sp.ra, sp.dec);
        if (o == null) {
          ok = false;
          break;
        }
        src.add((an.$1, an.$2));
        dst.add(o);
      }
      if (!ok) continue;
      final x1 = src[0].$1, y1 = src[0].$2, x2 = src[1].$1, y2 = src[1].$2, x3 = src[2].$1, y3 = src[2].$2;
      final det = x1 * (y2 - y3) - y1 * (x2 - x3) + (x2 * y3 - x3 * y2);
      if (det.abs() < 1e-6) continue;
      (double, double, double) solve(double v1, double v2, double v3) => (
            (v1 * (y2 - y3) - y1 * (v2 - v3) + (v2 * y3 - v3 * y2)) / det,
            (x1 * (v2 - v3) - v1 * (x2 - x3) + (x2 * v3 - x3 * v2)) / det,
            (x1 * (y2 * v3 - y3 * v2) - y1 * (x2 * v3 - x3 * v2) + v1 * (x2 * y3 - x3 * y2)) / det,
          );
      final (a, c, tx) = solve(dst[0].dx, dst[1].dx, dst[2].dx);
      final (b, d, ty) = solve(dst[0].dy, dst[1].dy, dst[2].dy);
      final img = ArtCache.shared.get(p.file);
      if (img == null) continue;
      final fullW = img.width.toDouble(), fullH = img.height.toDouble();
      final center = Offset(a * fullW / 2 + c * fullH / 2 + tx, b * fullW / 2 + d * fullH / 2 + ty);
      final reach = m.max(m.sqrt(a * a + b * b) * fullW, m.sqrt(c * c + d * d) * fullH);
      final dist = (center - focus).distance;
      if (reach <= 40 || reach >= 2.5 * maxDim || dist >= 1.6 * maxDim) continue;
      if (!(Offset.zero & size).inflate(reach).contains(center)) continue;
      var w = 1.0;
      if (mode == 2) {
        final sz = m.min(1.0, m.max(0.25, 0.9 * maxDim / reach));
        w = sz * (0.4 + 0.6 * m.max(0.0, 1 - dist / (0.8 * maxDim)));
      } else {
        final r = 0.55 * reach;
        if (dist >= r) continue;
        final x = 1 - dist / r;
        w = x * x * (3 - 2 * x);
      }
      items.add((img: img, t: _mat(a, b, c, d, tx, ty), reach: reach, w: w, d: dist, rect: Rect.fromLTWH(0, 0, fullW, fullH)));
    }
  }

  var list = items;
  if (mode == 2 && list.length > 10) {
    list.sort((x, y) => x.d.compareTo(y.d));
    list = list.take(10).toList();
  }
  list.sort((x, y) => y.reach.compareTo(x.reach));
  for (final it in list) {
    canvas.save();
    canvas.transform(it.t.storage);
    final paint = Paint()
      ..color = Colors.white.withOpacity((opacity * it.w).clamp(0.0, 1.0))
      ..filterQuality = FilterQuality.medium;
    canvas.drawImageRect(it.img, Rect.fromLTWH(0, 0, it.img.width.toDouble(), it.img.height.toDouble()), it.rect, paint);
    canvas.restore();
  }
}
