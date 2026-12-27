import 'dart:math' as m;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/astrology.dart' show obliquity;
import '../core/fmt.dart';
import '../core/planets.dart';
import '../core/scope.dart';
import '../core/sky_data.dart';
import '../core/theme.dart';
import 'stars_screen.dart';

({double dec, double ha}) _eqFromHor(double alt, double az, double lat) {
  final a = alt * rad, z = az * rad, p = lat * rad;
  final dec = m.asin((m.sin(p) * m.sin(a) + m.cos(p) * m.cos(a) * m.cos(z)).clamp(-1.0, 1.0));
  final ha = m.atan2(-m.sin(z) * m.cos(a), m.sin(a) * m.cos(p) - m.cos(a) * m.cos(z) * m.sin(p));
  return (dec: dec / rad, ha: norm360(ha / rad));
}

class AstrolabeScreen extends StatefulWidget {
  const AstrolabeScreen({super.key});
  @override
  State<AstrolabeScreen> createState() => _AstrolabeScreenState();
}

class _AstrolabeScreenState extends State<AstrolabeScreen> {
  bool full = false, live = true, lines = true, names = true, faint = true, labels = true, milky = false;
  double zoom = 1, baseZoom = 1;
  Offset pan = Offset.zero, basePan = Offset.zero, baseFocal = Offset.zero;
  DateTime date = DateTime.now();
  StarData? data;
  String? picked;
  String pickedText = '';
  Size lastSize = Size.zero;
  late final _timer = Stream.periodic(const Duration(seconds: 1));

  @override
  void initState() {
    super.initState();
    StarData.load().then((d) => mounted ? setState(() => data = d) : null);
    SkyDataLoader.shared.addListener(_r);
    SkyDataLoader.shared.bootstrap();
    _timer.listen((_) {
      if (mounted && live) setState(() => date = DateTime.now());
    });
  }

  void _r() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    SkyDataLoader.shared.removeListener(_r);
    super.dispose();
  }

  _Geo geo(Size s, double lat, double lon) => _Geo(s, zoom, pan, full, lat, lon, date);

  void _tap(Offset p, double lat, double lon) {
    final d = data;
    if (d == null) return;
    final g = geo(lastSize, lat, lon);
    final jd = g.jd;
    double best = 22;
    String? key;
    String text = '';
    void test(String k, double ra, double dec, String label) {
      final q = g.rete(ra, dec);
      final dist = (q - p).distance;
      if (dist < best) {
        best = dist;
        key = k;
        final h = horizontal(ra, dec, jd, lat, lon);
        text = '$label · altezza ${fnum(h.alt, 1)}°, azimut ${fnum(h.az, 0)}° ${cardinal(h.az)}${h.alt < 0 ? ' (sotto l\'orizzonte)' : ''}';
      }
    }

    for (final s in d.stars) {
      final q = starPosition(s.ra, s.dec, jd);
      test(s.id, q.ra, q.dec, '${s.name} (${s.designation})');
    }
    final sun = sunEq(jd), mo = moonEq(jd);
    test('sole', sun.ra, sun.dec, 'Sole');
    test('luna', mo.ra, mo.dec, 'Luna');
    for (final pl in observablePlanets) {
      final e = planetEq(pl, jd);
      test(pl.name, e.ra, e.dec, pl.italian);
    }
    setState(() {
      picked = key;
      pickedText = text;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pl = AppScope.of(context).place;
    return Scaffold(
      appBar: AppBar(title: const Text('Astrolabio'), actions: [
        IconButton(
          icon: const Icon(Icons.help_outline),
          onPressed: () => showDialog(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Come funziona'),
              content: const SingleChildScrollView(
                child: Text('L\'astrolabio è una mappa del cielo che ruota con il tempo. Il disco fisso (timpano) mostra il tuo orizzonte, i cerchi di uguale altezza e le linee dell\'azimut per il luogo in cui sei. La rete, con stelle, eclittica, Sole, Luna e pianeti, ruota sopra il timpano con l\'ora siderale.\n\n'
                    '• Dove un astro supera il cerchio bianco dell\'orizzonte, è sopra l\'orizzonte.\n• La Z è lo zenit, sulla verticale sopra di te.\n• I cerchi tratteggiati azzurri sono i crepuscoli civile, nautico e astronomico.\n• L\'anello esterno segna le ore solari, con le 12 in alto.\n\nPizzica per ingrandire, trascina per spostare, tocca un astro per i dettagli.'),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Chiudi'))],
            ),
          ),
        ),
      ]),
      body: Container(
        decoration: GT.background,
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              lastSize = Size(c.maxWidth, c.maxHeight);
              return Listener(
                onPointerSignal: (e) {
                  if (e is PointerScrollEvent) setState(() => zoom = (zoom * (e.scrollDelta.dy < 0 ? 1.12 : 1 / 1.12)).clamp(0.6, 12.0));
                },
                child: GestureDetector(
                  onScaleStart: (d) {
                    baseZoom = zoom;
                    basePan = pan;
                    baseFocal = d.focalPoint;
                  },
                  onScaleUpdate: (d) => setState(() {
                    zoom = (baseZoom * d.scale).clamp(0.6, 12.0);
                    pan = basePan + (d.focalPoint - baseFocal);
                  }),
                  onTapUp: (d) => _tap(d.localPosition, pl.lat, pl.lon),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _AstrolabePainter(this, geo(lastSize, pl.lat, pl.lon)),
                  ),
                ),
              );
            }),
          ),
          if (picked != null)
            Container(
              width: double.infinity,
              color: Colors.black38,
              padding: const EdgeInsets.all(8),
              child: Text(pickedText, style: const TextStyle(fontSize: 13)),
            ),
          Container(
            color: Colors.black45,
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Switch(value: live, onChanged: (v) => setState(() {
                      live = v;
                      if (v) date = DateTime.now();
                    })),
                const Text('Ora reale'),
                const Spacer(),
                SegmentedButton<bool>(
                  segments: const [ButtonSegment(value: false, label: Text('Classico')), ButtonSegment(value: true, label: Text('Tutto il cielo'))],
                  selected: {full},
                  onSelectionChanged: (s) => setState(() => full = s.first),
                ),
              ]),
              if (!live)
                Row(children: [
                  IconButton(onPressed: () => setState(() => date = date.subtract(const Duration(hours: 1))), icon: const Icon(Icons.keyboard_double_arrow_left)),
                  IconButton(onPressed: () => setState(() => date = date.subtract(const Duration(minutes: 10))), icon: const Icon(Icons.chevron_left)),
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(1900), lastDate: DateTime(2200));
                        if (d == null || !context.mounted) return;
                        final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(date));
                        if (t != null) setState(() => date = DateTime(d.year, d.month, d.day, t.hour, t.minute));
                      },
                      child: Text('${date.day}/${two(date.month)}/${date.year}  ${hm(date)}'),
                    ),
                  ),
                  IconButton(onPressed: () => setState(() => date = date.add(const Duration(minutes: 10))), icon: const Icon(Icons.chevron_right)),
                  IconButton(onPressed: () => setState(() => date = date.add(const Duration(hours: 1))), icon: const Icon(Icons.keyboard_double_arrow_right)),
                ]),
              Wrap(spacing: 6, children: [
                _chip('Figure', lines, (v) => lines = v),
                _chip('Nomi stelle', names, (v) => names = v),
                _chip('Stelle deboli', faint, (v) => faint = v),
                _chip('Costellazioni', labels, (v) => labels = v),
                _chip('Via Lattea', milky, (v) => milky = v),
                ActionChip(label: const Text('Ricentra'), onPressed: () => setState(() {
                      zoom = 1;
                      pan = Offset.zero;
                    })),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _chip(String t, bool v, void Function(bool) set) => FilterChip(label: Text(t), selected: v, onSelected: (x) => setState(() => set(x)));
}

class _Geo {
  final Size size;
  final double zoom, lat, lon;
  final Offset pan;
  final bool full;
  final DateTime date;
  _Geo(this.size, this.zoom, this.pan, this.full, this.lat, this.lon, this.date);
  Offset get center => Offset(size.width / 2 + pan.dx, size.height / 2 + pan.dy);
  double get radius => m.min(size.width, size.height) / 2 * 0.86 * zoom;
  double get jd => julianDate(date);
  double get lst => gmst(jd) + lon;
  double get _cap => m.tan((90 + 23.44) / 2 * rad);
  double radial(double dec) {
    final d = m.max(dec, -89.0);
    return full ? (90 - d) / 180 : m.tan((90 - d) / 2 * rad) / _cap;
  }

  Offset point(double dec, double angle) {
    final r = radial(dec), a = angle * rad;
    return Offset(center.dx + radius * r * m.sin(a), center.dy - radius * r * m.cos(a));
  }

  Offset rete(double ra, double dec) => point(dec, lst - ra);
}

class _AstrolabePainter extends CustomPainter {
  final _AstrolabeScreenState s;
  final _Geo g;
  _AstrolabePainter(this.s, this.g);

  @override
  void paint(Canvas canvas, Size size) {
    final c = g.center, radius = g.radius, jd = g.jd, lat = g.lat;
    final face = Rect.fromCircle(center: c, radius: radius);
    canvas.drawCircle(c, radius, Paint()..shader = const RadialGradient(colors: [Color(0xFF1F2B29), Color(0xFF0F1614)]).createShader(face));
    canvas.save();
    canvas.clipPath(Path()..addOval(face));
    final line = Paint()..style = PaintingStyle.stroke;
    Path curve(List<Offset> pts) {
      final p = Path();
      for (var i = 0; i < pts.length; i++) {
        i == 0 ? p.moveTo(pts[i].dx, pts[i].dy) : p.lineTo(pts[i].dx, pts[i].dy);
      }
      return p;
    }

    double rAt(double dec) => radius * g.radial(dec);
    Path altCircle(double alt) => curve([
          for (var az = 0.0; az <= 360; az += 3)
            () {
              final e = _eqFromHor(alt, az, lat);
              return g.point(e.dec, e.ha);
            }()
        ]);
    Path azLine(double az) => curve([
          for (var alt = 0.0; alt <= 90; alt += 3)
            () {
              final e = _eqFromHor(alt, az, lat);
              return g.point(e.dec, e.ha);
            }()
        ]);
    canvas.drawCircle(c, rAt(0), line..color = Colors.white30..strokeWidth = 1.2);
    canvas.drawCircle(c, rAt(23.44), line..color = Colors.white24..strokeWidth = 0.8);
    if (g.full) canvas.drawCircle(c, rAt(-23.44), line);
    for (var az = 0.0; az < 360; az += 30) {
      canvas.drawPath(azLine(az), line..color = Colors.white12..strokeWidth = 0.7);
    }
    for (var alt = 10.0; alt <= 80; alt += 10) {
      canvas.drawPath(altCircle(alt), line..color = Colors.white24..strokeWidth = 0.8);
    }
    for (final alt in [-6.0, -12.0, -18.0]) {
      final p = altCircle(alt);
      for (final mt in p.computeMetrics()) {
        var d = 0.0;
        while (d < mt.length) {
          canvas.drawPath(mt.extractPath(d, d + 3), Paint()..style = PaintingStyle.stroke..color = const Color(0x597399FF)..strokeWidth = 0.9);
          d += 6;
        }
      }
    }
    canvas.drawPath(altCircle(0), line..color = Colors.white..strokeWidth = 2);
    canvas.drawLine(Offset(c.dx, c.dy - radius), Offset(c.dx, c.dy + radius), line..color = Colors.white38..strokeWidth = 1);

    final tp = TextPainter(textDirection: TextDirection.ltr);
    void text(String t, Offset o, double sz, Color col, {bool left = false, bool bold = false, bool italic = false}) {
      tp.text = TextSpan(text: t, style: TextStyle(fontSize: sz, color: col, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, fontStyle: italic ? FontStyle.italic : FontStyle.normal));
      tp.layout();
      tp.paint(canvas, left ? Offset(o.dx, o.dy - tp.height / 2) : o - Offset(tp.width / 2, tp.height / 2));
    }

    final z = g.point(lat, 0);
    canvas.drawCircle(z, 3, Paint()..color = Colors.white);
    text('Z', z + const Offset(6, 0), 10, Colors.white, left: true, bold: true);
    for (final (lb, az) in [('E', 90.0), ('O', 270.0)]) {
      final e = _eqFromHor(0, az, lat);
      final p = g.point(e.dec, e.ha);
      text(lb, p + Offset(az < 180 ? -12 : 12, 0), 12, Colors.white, bold: true);
    }

    // rete
    final eps = obliquity(jd);
    Offset eclip(double lam) {
      final l = lam * rad, e = eps * rad;
      final ra = m.atan2(m.sin(l) * m.cos(e), m.cos(l)) / rad;
      final dec = m.asin(m.sin(e) * m.sin(l)) / rad;
      return g.rete(norm360(ra), dec);
    }

    canvas.drawPath(curve([for (var l = 0.0; l <= 360; l += 2) eclip(l)]), line..color = GT.brass.withOpacity(0.9)..strokeWidth = 1.8);
    const zod = ['Ari', 'Tau', 'Gem', 'Cnc', 'Leo', 'Vir', 'Lib', 'Sco', 'Sgr', 'Cap', 'Aqr', 'Psc'];
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(eclip(i * 30.0), 2, Paint()..color = GT.brass);
      if (!s.labels) text(zod[i], eclip(i * 30.0 + 15), 8, GT.brass);
    }
    final snap = SkyDataLoader.shared.snapshot;
    Offset rp(double ra, double dec) {
      final q = starPosition(ra, dec, jd);
      return g.rete(q.ra, q.dec);
    }

    if (s.milky) {
      final mp = Paint()..color = const Color(0x14C8DCFF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      for (final ring in snap.milkyWay) {
        final p = curve([for (final q in ring) rp(q.ra, q.dec)])..close();
        canvas.drawPath(p, mp);
      }
    }
    if (s.lines) {
      final lp = Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0x8073A6F2);
      final path = Path();
      for (final poly in snap.constellationLines) {
        for (var i = 0; i < poly.length; i++) {
          final p = rp(poly[i].ra, poly[i].dec);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(path, lp);
    }
    final screen = (Offset.zero & size).inflate(40);
    bool inside(Offset p) => (p - c).distance <= radius && screen.contains(p);
    final zf = g.zoom;
    final sizeF = m.min(2.0, 0.85 + 0.15 * zf);
    var labelLimit = 1.7 + 1.4 * (m.log(m.max(zf, 1)) / m.ln2);
    if (zf >= 6) labelLimit = 99;
    if (s.faint && snap.stars.isNotEmpty) {
      final lim = m.min(6.6, 3.6 + 1.4 * (m.log(m.max(zf, 1)) / m.ln2));
      const pal = [Color(0xFFB8D1FF), Color(0xFFFFFAF0), Color(0xFFFFE69E), Color(0xFFFFBF80)];
      final paints = [for (final col in pal) Paint()..color = col];
      for (final st in snap.stars) {
        if (st.mag > lim) break;
        final p = rp(st.ra, st.dec);
        if (!inside(p)) continue;
        final d = m.max(1.0, 5.0 - 0.72 * st.mag) * sizeF;
        canvas.drawCircle(p, d / 2, paints[st.bv < 0.25 ? 0 : (st.bv < 0.8 ? 1 : (st.bv < 1.2 ? 2 : 3))]);
      }
    }
    final d = s.data;
    if (d != null) {
      for (final st in d.stars) {
        final q = starPosition(st.ra, st.dec, jd);
        final p = g.rete(q.ra, q.dec);
        if (!inside(p)) continue;
        final dd = m.max(1.8, 4.6 - 1.0 * (st.mag + 1.5)) * sizeF;
        canvas.drawCircle(p, dd / 2, Paint()..color = const Color(0xFFFFF7D9));
        final sp = st.id == s.picked;
        if (s.names && (st.mag <= labelLimit || sp)) text(st.name, p + Offset(dd / 2 + 2, 0), 9, Colors.white.withOpacity(sp ? 1 : 0.75), left: true, bold: sp);
        if (sp) canvas.drawCircle(p, 11, Paint()..style = PaintingStyle.stroke..color = GT.signal..strokeWidth = 2);
      }
      if (s.lines && s.labels) {
        final full = zf >= 1.6;
        for (final k in d.cons) {
          final p = g.rete(k.ra, k.dec);
          if (!screen.contains(p) || (p - c).distance > radius * 0.97) continue;
          text(full ? k.italian.toUpperCase() : k.id, p, full ? 9 : 8, GT.brass.withOpacity(0.6), bold: true);
        }
      }
    }
    // Luna, Sole, pianeti
    final mo = moonEq(jd), sun = sunEq(jd);
    final pm = g.rete(mo.ra, mo.dec), ps = g.rete(sun.ra, sun.dec);
    canvas.drawCircle(pm, 5, Paint()..color = const Color(0xFFEBEBEB));
    text('Luna', pm + const Offset(8, 0), 8, Colors.white70, left: true);
    canvas.drawCircle(ps, 7, Paint()..color = const Color(0xFFFFD133));
    text('Sole', ps + const Offset(10, 0), 9, const Color(0xFFFFD966), left: true, bold: true);
    for (final pl in observablePlanets) {
      final e = planetEq(pl, jd);
      final p = g.rete(e.ra, e.dec);
      if (!inside(p)) continue;
      canvas.drawCircle(p, 3.2, Paint()..color = GT.teal);
      text(pl.italian, p + const Offset(6, 0), 8, GT.teal, left: true);
      if (pl.name == s.picked) canvas.drawCircle(p, 11, Paint()..style = PaintingStyle.stroke..color = GT.signal..strokeWidth = 2);
    }
    for (final (k, p) in [('sole', ps), ('luna', pm)]) {
      if (k == s.picked) canvas.drawCircle(p, 12, Paint()..style = PaintingStyle.stroke..color = GT.signal..strokeWidth = 2);
    }
    canvas.restore();

    canvas.drawCircle(c, radius, Paint()..style = PaintingStyle.stroke..color = GT.brass..strokeWidth = 5);
    if (zf <= 3) {
      for (var h = 0; h < 24; h++) {
        final a = (h - 12) * 15 * rad;
        final p1 = Offset(c.dx + (radius + 4) * m.sin(a), c.dy - (radius + 4) * m.cos(a));
        final p2 = Offset(c.dx + (radius + 12) * m.sin(a), c.dy - (radius + 12) * m.cos(a));
        canvas.drawLine(p1, p2, Paint()..color = GT.brass..strokeWidth = h % 6 == 0 ? 2 : 1);
        if (h % 3 == 0) text('$h', Offset(c.dx + (radius + 22) * m.sin(a), c.dy - (radius + 22) * m.cos(a)), 9, GT.brass);
      }
    }
  }

  @override
  bool shouldRepaint(_AstrolabePainter o) => true;
}
