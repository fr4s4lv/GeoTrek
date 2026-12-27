import 'dart:math' as m;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/art.dart';
import '../core/compass.dart';
import '../core/astro.dart';
import 'sky_art.dart';
import '../core/moon.dart';
import '../core/planets.dart';
import '../core/scope.dart';
import '../core/sky_data.dart';
import '../core/fmt.dart';

/// Proiezione stereografica (come SkyProjection dell'app iOS).
class SkyProj {
  final double az0, alt0, fov;
  final Size size;
  late final double fx, fy, fz, rx, ry, ux, uy, uz, scale;
  SkyProj(this.az0, this.alt0, this.fov, this.size) {
    final a = az0 * rad, h = alt0 * rad;
    fx = m.sin(a) * m.cos(h);
    fy = m.cos(a) * m.cos(h);
    fz = m.sin(h);
    rx = m.cos(a);
    ry = -m.sin(a);
    ux = -m.sin(a) * m.sin(h);
    uy = -m.cos(a) * m.sin(h);
    uz = m.cos(h);
    scale = (m.min(size.width, size.height) / 2) / (2 * m.tan(fov * rad / 4));
  }

  /// Vettore camera di (est, nord, alto).
  List<double> camera(double e, double n, double u) =>
      [e * rx + n * ry, e * ux + n * uy + u * uz, e * fx + n * fy + u * fz];

  Offset screen(List<double> v) {
    final k = 2 / (1 + v[2]);
    return Offset(size.width / 2 + scale * k * v[0], size.height / 2 - scale * k * v[1]);
  }

  Offset? project(double e, double n, double u) {
    final v = camera(e, n, u);
    if (v[2] < -0.97) return null;
    return screen(v);
  }
}

class PlanetariumScreen extends StatefulWidget {
  const PlanetariumScreen({super.key});
  @override
  State<PlanetariumScreen> createState() => _PlanetariumScreenState();
}

class _PlanetariumScreenState extends State<PlanetariumScreen> {
  double az = 180, alt = 35, fov = 90;
  DateTime when = DateTime.now();
  bool live = true;
  bool lines = true, milky = true, labels = true;
  int artMode = 0, artStyle = 0;
  ArtData? artData;
  bool follow = false;
  final compass = Compass();
  double _fov0 = 90;

  @override
  void initState() {
    super.initState();
    SkyDataLoader.shared.addListener(_refresh);
    SkyDataLoader.shared.bootstrap();
    ArtCache.shared.addListener(_refresh);
    compass.addListener(() {
      if (!mounted || !follow) return;
      final a = compass.cameraAzimuth, e = compass.cameraElevation;
      if (a != null && e != null) setState(() {
        az = a;
        alt = e.clamp(-89.0, 89.0);
      });
    });
    ArtData.load().then((d) => mounted ? setState(() => artData = d) : null);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SkyDataLoader.shared.removeListener(_refresh);
    ArtCache.shared.removeListener(_refresh);
    compass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).place;
    final loader = SkyDataLoader.shared;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Planetario'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.tune),
            onSelected: (v) => setState(() {
              if (v == 'lines') lines = !lines;
              if (v == 'milky') milky = !milky;
              if (v == 'labels') labels = !labels;
              if (v == 'follow') {
                follow = !follow;
                if (follow) compass.start();
              }
              if (v == 'art0') artMode = 0;
              if (v == 'art1') artMode = 1;
              if (v == 'art2') artMode = 2;
              if (v == 'style0') artStyle = 0;
              if (v == 'style1') artStyle = 1;
              if (v == 'now') {
                when = DateTime.now();
                live = true;
              }
              if (v == 'reload') loader.download();
            }),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: 'lines', checked: lines, child: const Text('Linee delle costellazioni')),
              CheckedPopupMenuItem(value: 'milky', checked: milky, child: const Text('Via Lattea')),
              CheckedPopupMenuItem(value: 'labels', checked: labels, child: const Text('Nomi')),
              if (AppScope.of(context).caps.magnetometer && AppScope.of(context).caps.accelerometer)
                CheckedPopupMenuItem(value: 'follow', checked: follow, child: const Text('Segui il telefono (sensori)'))
              else
                const PopupMenuItem(enabled: false, child: Text('Sensori non disponibili su questo dispositivo')),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(value: 'art0', checked: artMode == 0, child: const Text('Immagini: spente')),
              CheckedPopupMenuItem(value: 'art1', checked: artMode == 1, child: const Text('Immagini: al puntamento')),
              CheckedPopupMenuItem(value: 'art2', checked: artMode == 2, child: const Text('Immagini: tutte')),
              CheckedPopupMenuItem(value: 'style0', checked: artStyle == 0, child: const Text('Stile: atlante celeste')),
              CheckedPopupMenuItem(value: 'style1', checked: artStyle == 1, child: const Text('Stile: Hevelius (1690)')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'now', child: Text('Torna a adesso')),
              const PopupMenuItem(value: 'reload', child: Text('Riscarica il catalogo')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Listener(
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) setState(() => fov = (fov * (e.scrollDelta.dy > 0 ? 1.1 : 0.9)).clamp(5, 150));
            },
            child: GestureDetector(
              onScaleStart: (_) => _fov0 = fov,
              onScaleUpdate: (d) => setState(() {
                final k = fov / 90;
                if (!follow) {
                  az = norm360(az - d.focalPointDelta.dx * 0.25 * k);
                  alt = (alt + d.focalPointDelta.dy * 0.25 * k).clamp(-89, 89);
                }
                if (d.scale != 1) fov = (_fov0 / d.scale).clamp(5, 150);
              }),
              child: LayoutBuilder(
                builder: (context, c) => CustomPaint(
                  size: Size(c.maxWidth, c.maxHeight),
                  painter: _SkyPainter(
                    snap: loader.snapshot,
                    when: when,
                    lat: place.lat,
                    lon: place.lon,
                    az: az,
                    alt: alt,
                    fov: fov,
                    lines: lines,
                    milky: milky,
                    labels: labels,
                    art: artData,
                    artMode: artMode,
                    artStyle: artStyle,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (loader.status != null)
          Container(
            width: double.infinity,
            color: Colors.black54,
            padding: const EdgeInsets.all(8),
            child: Text(loader.status!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
          ),
        Container(
          color: const Color(0xFF0B0F14),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(children: [
            Text('${when.day}/${two(when.month)} ${hm(when)}', style: const TextStyle(fontSize: 13)),
            Expanded(
              child: Slider(
                min: -12,
                max: 12,
                value: 0,
                onChanged: (v) => setState(() {
                  when = when.add(Duration(minutes: (v * 10).round()));
                  live = false;
                }),
              ),
            ),
            IconButton(
              tooltip: 'Scegli la data',
              icon: const Icon(Icons.event),
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: when, firstDate: DateTime(1900), lastDate: DateTime(2200));
                if (d != null) setState(() => when = DateTime(d.year, d.month, d.day, when.hour, when.minute));
              },
            ),
          ]),
        ),
      ]),
    );
  }
}

class _SkyPainter extends CustomPainter {
  final SkySnapshot snap;
  final DateTime when;
  final double lat, lon, az, alt, fov;
  final bool lines, milky, labels;
  final ArtData? art;
  final int artMode, artStyle;
  _SkyPainter({
    this.art,
    this.artMode = 0,
    this.artStyle = 0,
    required this.snap,
    required this.when,
    required this.lat,
    required this.lon,
    required this.az,
    required this.alt,
    required this.fov,
    required this.lines,
    required this.milky,
    required this.labels,
  });

  static Color _starColor(double bv) {
    if (bv < -0.1) return const Color(0xFFA9C4FF);
    if (bv < 0.3) return const Color(0xFFD6E2FF);
    if (bv < 0.6) return const Color(0xFFFFF6E8);
    if (bv < 1.0) return const Color(0xFFFFE2B5);
    if (bv < 1.5) return const Color(0xFFFFB87A);
    return const Color(0xFFFF9A6B);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final jd = julianDate(when);
    final proj = SkyProj(az, alt, fov, size);
    final lst = (gmst(jd) + lon) * rad;
    final sinLst = m.sin(lst), cosLst = m.cos(lst);
    final sinP = m.sin(lat * rad), cosP = m.cos(lat * rad);

    // equatoriale (vettore) -> orizzontale (est, nord, alto)
    List<double> hor(double vx, double vy, double vz) {
      final hx = cosLst * vx + sinLst * vy;
      final east = -(sinLst * vx - cosLst * vy);
      final north = cosP * vz - sinP * hx;
      final up = sinP * vz + cosP * hx;
      return [east, north, up];
    }

    List<double> horRaDec(double ra, double dec) {
      final d = dec * rad, a = ra * rad;
      return hor(m.cos(d) * m.cos(a), m.cos(d) * m.sin(a), m.sin(d));
    }

    // cielo: più scuro in alto, più chiaro all'orizzonte
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF02040A), Color(0xFF07101E)],
        ).createShader(Offset.zero & size),
    );

    // Via Lattea
    if (milky) {
      final paint = Paint()..color = const Color(0x1AAAC0E6);
      for (final ring in snap.milkyWay) {
        final cam = [for (final p in ring) _cam(proj, horRaDec(p.ra, p.dec))];
        final clipped = _clip(cam, -0.2);
        if (clipped.length < 3) continue;
        final path = Path();
        for (var i = 0; i < clipped.length; i++) {
          final o = proj.screen(clipped[i]);
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }

    // tavole illustrate (atlante o Hevelius), sotto linee e stelle
    if (artMode > 0 && art != null) {
      drawSkyArt(canvas, size, art!, snap, mode: artMode, style: artStyle, opacity: 0.45, project: (ra, dec) {
        final h = horRaDec(ra, dec);
        return proj.project(h[0], h[1], h[2]);
      });
    }

    // linee delle costellazioni
    if (lines) {
      final lp = Paint()
        ..color = const Color(0x553C78B4)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      for (final l in snap.constellationLines) {
        Offset? prev;
        for (final p in l) {
          final h = horRaDec(p.ra, p.dec);
          final o = proj.project(h[0], h[1], h[2]);
          if (o != null && prev != null && (o - prev).distance < size.longestSide) canvas.drawLine(prev, o, lp);
          prev = o;
        }
      }
    }

    // stelle (precessione trascurata: il catalogo è J2000, errore < 0,4° fino al 2050)
    final limit = 4.2 + (90 - fov.clamp(5, 150)) / 28; // magnitudine limite in base allo zoom
    final sp = Paint();
    for (final s in snap.stars) {
      if (s.mag > limit) break;
      final h = hor(s.vx, s.vy, s.vz);
      final o = proj.project(h[0], h[1], h[2]);
      if (o == null) continue;
      if (o.dx < -10 || o.dy < -10 || o.dx > size.width + 10 || o.dy > size.height + 10) continue;
      final r = (m.max(0.6, 3.4 - s.mag * 0.55)) * (1 + (90 - fov).clamp(0, 80) / 160);
      sp.color = _starColor(s.bv);
      if (s.mag < 1.5) {
        sp.maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.2);
        canvas.drawCircle(o, r * 2, sp..color = sp.color.withOpacity(0.35));
        sp.maskFilter = null;
        sp.color = _starColor(s.bv);
      }
      canvas.drawCircle(o, r, sp);
    }

    // Sole, Luna, pianeti
    final tp = TextPainter(textDirection: TextDirection.ltr);
    void body(Equ e, String name, Color col, double radius) {
      final h = horRaDec(e.ra, e.dec);
      final o = proj.project(h[0], h[1], h[2]);
      if (o == null) return;
      canvas.drawCircle(o, radius, Paint()..color = col);
      if (labels) {
        tp.text = TextSpan(text: name, style: const TextStyle(color: Color(0xFFE6D9B5), fontSize: 12));
        tp.layout();
        tp.paint(canvas, o + Offset(radius + 3, -6));
      }
    }

    final sun = sunEq(jd);
    final sunAlt = horizontal(sun.ra, sun.dec, jd, lat, lon).alt;
    body(sun, 'Sole', const Color(0xFFFFE08A), 9);
    final mo = moonEq(jd);
    body(mo, 'Luna', const Color(0xFFEDE6D0), 8);
    for (final p in observablePlanets) {
      final pos = planetPosition(p, jd);
      body(Equ(pos.ra, pos.dec), p.italian, const Color(0xFFFFD9A0), m.max(2.5, 4.5 - pos.magnitude * 0.25).clamp(2.5, 6.0).toDouble());
    }

    // luce del giorno
    if (sunAlt > -6) {
      final t = ((sunAlt + 6) / 12).clamp(0.0, 1.0);
      canvas.drawRect(Offset.zero & size, Paint()..color = Color.fromRGBO(70, 120, 190, 0.75 * t));
    }

    // orizzonte e terreno
    final horizon = Path();
    var started = false;
    for (var a = 0; a <= 360; a += 3) {
      final o = proj.project(m.sin(a * rad), m.cos(a * rad), 0);
      if (o == null) {
        started = false;
        continue;
      }
      if (!started) {
        horizon.moveTo(o.dx, o.dy);
        started = true;
      } else {
        horizon.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(horizon, Paint()..style = PaintingStyle.stroke..color = const Color(0xFFC9A34A)..strokeWidth = 1.5);

    // punti cardinali
    const names = {0: 'N', 45: 'NE', 90: 'E', 135: 'SE', 180: 'S', 225: 'SO', 270: 'O', 315: 'NO'};
    names.forEach((a, n) {
      final o = proj.project(m.sin(a * rad), m.cos(a * rad), 0);
      if (o == null) return;
      tp.text = TextSpan(text: n, style: TextStyle(color: const Color(0xFFC9A34A), fontSize: a % 90 == 0 ? 16 : 11, fontWeight: FontWeight.w700));
      tp.layout();
      tp.paint(canvas, o + Offset(-tp.width / 2, 4));
    });
  }

  List<double> _cam(SkyProj p, List<double> h) => p.camera(h[0], h[1], h[2]);

  /// Sutherland–Hodgman contro z > zmin (spazio camera), come drawClipped dell'app iOS.
  List<List<double>> _clip(List<List<double>> pts, double zmin) {
    final out = <List<double>>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      final ina = a[2] > zmin, inb = b[2] > zmin;
      if (ina) out.add(a);
      if (ina != inb) {
        final t = (zmin - a[2]) / (b[2] - a[2]);
        out.add([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, zmin]);
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(_SkyPainter o) => true;
}
