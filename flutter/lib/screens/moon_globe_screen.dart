import 'dart:math' as m;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/moon.dart';
import '../core/theme.dart';
import 'moon_map_screen.dart';

/// Globo lunare: sfera texturizzata con le tessere NASA LRO WAC, da ruotare col dito.
class MoonGlobeScreen extends StatefulWidget {
  const MoonGlobeScreen({super.key});
  @override
  State<MoonGlobeScreen> createState() => _MoonGlobeScreenState();
}

class _MoonGlobeScreenState extends State<MoonGlobeScreen> {
  static const z = 2; // 8 x 4 tessere
  double lon0 = 0, lat0 = 0, zoom = 1, baseZoom = 1;
  bool lit = true;
  int loaded = 0;

  @override
  void initState() {
    super.initState();
    MoonTiles.shared.addListener(_r);
    _request();
  }

  void _request() {
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 8; x++) {
        MoonTiles.shared.request(z, x, y);
      }
    }
  }

  void _r() {
    if (!mounted) return;
    var n = 0;
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 8; x++) {
        if (MoonTiles.shared.get(z, x, y) != null) n++;
      }
    }
    if (n < 32) _request();
    setState(() => loaded = n);
  }

  @override
  void dispose() {
    MoonTiles.shared.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = moonState(DateTime.now());
    final sunLon = 180 - st.elongation;
    return Scaffold(
      appBar: AppBar(title: const Text('Globo lunare')),
      body: Container(
        decoration: GT.background,
        child: Column(children: [
          Expanded(
            child: Listener(
              onPointerSignal: (e) {
                if (e is PointerScrollEvent) setState(() => zoom = (zoom * (e.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1)).clamp(0.6, 3.0));
              },
              child: GestureDetector(
                onScaleStart: (d) => baseZoom = zoom,
                onScaleUpdate: (d) => setState(() {
                  zoom = (baseZoom * d.scale).clamp(0.6, 3.0);
                  final k = 0.35 / zoom;
                  lon0 = ((lon0 - d.focalPointDelta.dx * k + 540) % 360) - 180;
                  lat0 = (lat0 + d.focalPointDelta.dy * k).clamp(-85.0, 85.0);
                }),
                child: CustomPaint(size: Size.infinite, painter: _GlobePainter(this, sunLon)),
              ),
            ),
          ),
          Container(
            color: Colors.black45,
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (loaded < 32) Text('Scarico la superficie… $loaded/32 (serve internet)', style: const TextStyle(fontSize: 12, color: Colors.white70)),
              Row(children: [
                Switch(value: lit, onChanged: (v) => setState(() => lit = v)),
                const Expanded(child: Text('Illuminazione di adesso (fase)')),
                TextButton(onPressed: () => setState(() {
                      lon0 = 0;
                      lat0 = 0;
                      zoom = 1;
                    }), child: const Text('Lato visibile')),
                TextButton(onPressed: () => setState(() {
                      lon0 = 180;
                      lat0 = 0;
                    }), child: const Text('Lato nascosto')),
              ]),
              const Text('Trascina per ruotare, pizzica per ingrandire.', style: TextStyle(fontSize: 11, color: Colors.white54)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _GlobePainter extends CustomPainter {
  final _MoonGlobeScreenState s;
  final double sunLon;
  _GlobePainter(this.s, this.sunLon);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = m.min(size.width, size.height) / 2 * 0.9 * s.zoom;
    canvas.drawCircle(c, R, Paint()..color = const Color(0xFF222222));
    final lon0 = s.lon0 * rad, lat0 = s.lat0 * rad;
    final sl = sunLon * rad;
    // direzione del Sole nel sistema della sfera (lat 0)
    final sx = m.cos(0) * m.sin(sl - lon0);
    final sy = m.cos(lat0) * 0 - m.sin(lat0) * m.cos(sl - lon0);
    final sz = m.sin(lat0) * 0 + m.cos(lat0) * m.cos(sl - lon0);
    const n = 6;
    for (var ty = 0; ty < 4; ty++) {
      for (var tx = 0; tx < 8; tx++) {
        final img = MoonTiles.shared.get(_MoonGlobeScreenState.z, tx, ty);
        if (img == null) continue;
        final pos = <double>[];
        final tex = <double>[];
        final col = <int>[];
        final idx = <int>[];
        var vis = false;
        for (var j = 0; j <= n; j++) {
          for (var i = 0; i <= n; i++) {
            final lon = (-180 + (tx + i / n) * 45) * rad;
            final lat = (90 - (ty + j / n) * 45) * rad;
            final dl = lon - lon0;
            final x = m.cos(lat) * m.sin(dl);
            final y = m.cos(lat0) * m.sin(lat) - m.sin(lat0) * m.cos(lat) * m.cos(dl);
            final zc = m.sin(lat0) * m.sin(lat) + m.cos(lat0) * m.cos(lat) * m.cos(dl);
            if (zc > -0.05) vis = true;
            pos..add(c.dx + R * x)..add(c.dy - R * y);
            tex..add(i / n * img.width)..add(j / n * img.height);
            var b = 1.0;
            if (s.lit) b = (x * sx + y * sy + zc * sz).clamp(0.0, 1.0) * 0.97 + 0.03;
            final v = (255 * b).round();
            col.add(0xFF000000 | (v << 16) | (v << 8) | v);
          }
        }
        if (!vis) continue;
        for (var j = 0; j < n; j++) {
          for (var i = 0; i < n; i++) {
            final a = j * (n + 1) + i, b = a + 1, d = a + n + 1, e = d + 1;
            // salta i quadrati sul retro (controllo su un vertice)
            final cz = _front(pos, a, b, d, e, c);
            if (!cz) continue;
            idx.addAll([a, b, d, b, e, d]);
          }
        }
        if (idx.isEmpty) continue;
        final vertices = ui.Vertices.raw(
          VertexMode.triangles,
          Float32List.fromList(pos),
          textureCoordinates: Float32List.fromList(tex),
          colors: Int32List.fromList(col),
          indices: Uint16List.fromList(idx),
        );
        final paint = Paint()
          ..shader = ImageShader(img, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage)
          ..filterQuality = FilterQuality.medium;
        canvas.drawVertices(vertices, BlendMode.modulate, paint);
      }
    }
    canvas.drawCircle(c, R, Paint()..style = PaintingStyle.stroke..color = Colors.white12..strokeWidth = 1);
  }

  // un quadrato è sul fronte se l'orientamento dei suoi vertici è antiorario nello schermo
  bool _front(List<double> p, int a, int b, int d, int e, Offset c) {
    double ax = p[a * 2], ay = p[a * 2 + 1], bx = p[b * 2], by = p[b * 2 + 1], dx = p[d * 2], dy = p[d * 2 + 1];
    final cross = (bx - ax) * (dy - ay) - (by - ay) * (dx - ax);
    return cross > 0;
  }

  @override
  bool shouldRepaint(_GlobePainter o) => true;
}
