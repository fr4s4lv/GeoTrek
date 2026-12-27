import 'dart:async';
import 'dart:convert';
import 'dart:math' as m;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../core/theme.dart';
import '../core/fmt.dart';

class MoonFeature {
  final String name, italian, kind, note; // kind: m mare, c cratere, r rilievi, l missione
  final double lat, lon, size;
  MoonFeature(List j)
      : name = j[0],
        italian = j[1],
        kind = j[2],
        lat = (j[3] as num).toDouble(),
        lon = (j[4] as num).toDouble(),
        size = (j[5] as num).toDouble(),
        note = j[6];
  String get display => italian.isEmpty ? name : italian;
  String get kindName => const {'m': 'Mare / bacino scuro', 'c': 'Cratere', 'r': 'Monti, rupi e valli', 'l': 'Missione sulla Luna'}[kind]!;
  double get minZoom {
    switch (kind) {
      case 'l':
        return 3;
      case 'm':
        return size >= 300 ? 1 : 2.5;
      case 'c':
        return size >= 150 ? 1.6 : (size >= 80 ? 3 : (size >= 40 ? 4.5 : (size >= 20 ? 5.5 : 6.5)));
      default:
        return size >= 400 ? 2 : 4.5;
    }
  }
}

/// Mosaico LRO WAC (NASA Moon Trek), pubblico dominio. Tasselli quadrati: al livello z ci sono 2^(z+1) colonne e 2^z righe.
class MoonTiles extends ChangeNotifier {
  static final MoonTiles shared = MoonTiles();
  static const maxZoom = 7;
  final _img = <String, ui.Image>{};
  final _loading = <String>{};
  final _failed = <String, DateTime>{};
  final _order = <String>[];

  static String _key(int z, int x, int y) => '$z/$x/$y';
  ui.Image? get(int z, int x, int y) => _img[_key(z, x, y)];

  void request(int z, int x, int y) {
    final k = _key(z, x, y);
    if (_img.containsKey(k) || _loading.contains(k) || _loading.length > 12) return;
    final f = _failed[k];
    if (f != null && DateTime.now().difference(f) < const Duration(seconds: 30)) return;
    _loading.add(k);
    _fetch(z, x, y, k);
  }

  Future<void> _fetch(int z, int x, int y, String k) async {
    try {
      final r = await http
          .get(Uri.parse('https://trek.nasa.gov/tiles/Moon/EQ/LRO_WAC_Mosaic_Global_303ppd_v02/1.0.0/default/default028mm/$z/$y/$x.jpg'))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final codec = await ui.instantiateImageCodec(r.bodyBytes);
        final fr = await codec.getNextFrame();
        _img[k] = fr.image;
        _order.add(k);
        while (_order.length > 400) {
          _img.remove(_order.removeAt(0))?.dispose();
        }
      } else {
        _failed[k] = DateTime.now();
      }
    } catch (_) {
      _failed[k] = DateTime.now();
    }
    _loading.remove(k);
    notifyListeners();
  }
}

class MoonMapScreen extends StatefulWidget {
  const MoonMapScreen({super.key});
  @override
  State<MoonMapScreen> createState() => _MoonMapScreenState();
}

class _MoonMapScreenState extends State<MoonMapScreen> {
  double lon = 0, lat = 10;
  double zf = 1.2; // zoom continuo
  double _zf0 = 1.2;
  List<MoonFeature> features = [];
  bool showLabels = true;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    MoonTiles.shared.addListener(_r);
    rootBundle.loadString('assets/dati/luna_nomi.json').then((s) {
      final l = [for (final j in jsonDecode(s) as List) MoonFeature(j as List)]..sort((a, b) => b.size.compareTo(a.size));
      if (mounted) setState(() => features = l);
    });
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    MoonTiles.shared.removeListener(_r);
    super.dispose();
  }

  /// Pixel per grado a questo zoom (mosaico a 256 px per tassello).
  double get ppd => 256 * m.pow(2, zf + 1) / 360;

  void _goTo(MoonFeature f) {
    setState(() {
      lon = f.lon;
      lat = f.lat;
      zf = m.max(zf, f.size > 300 ? 2.0 : (f.size > 60 ? 3.5 : 5.0));
    });
  }

  Future<void> _search() async {
    final c = TextEditingController();
    final f = await showDialog<MoonFeature>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final q = c.text.trim().toLowerCase();
          final res = q.length < 2
              ? <MoonFeature>[]
              : features.where((f) => f.name.toLowerCase().contains(q) || f.italian.toLowerCase().contains(q)).take(40).toList();
          return AlertDialog(
            title: const Text('Cerca un luogo lunare'),
            content: SizedBox(
              width: 360,
              height: 420,
              child: Column(children: [
                TextField(controller: c, autofocus: true, onChanged: (_) => set(() {}), decoration: const InputDecoration(hintText: 'Es. Tycho, Mare Tranquillitatis, Apollo 11')),
                Expanded(
                  child: ListView(children: [
                    for (final f in res)
                      ListTile(dense: true, title: Text(f.display), subtitle: Text(f.kindName), onTap: () => Navigator.pop(ctx, f)),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    );
    if (f != null) {
      _goTo(f);
      _showInfo(f);
    }
  }

  void _showInfo(MoonFeature f) {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.display, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            if (f.italian.isNotEmpty && f.italian != f.name) Text(f.name, style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 6),
            Text('${f.kindName} · ${f.size >= 10 ? f.size.round() : fnum(f.size, 1)} km'),
            Text('${fnum(f.lat.abs(), 2)}° ${f.lat >= 0 ? 'N' : 'S'}, ${fnum(f.lon.abs(), 2)}° ${f.lon >= 0 ? 'E' : 'O'}', style: const TextStyle(color: GT.brass)),
            if (f.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(f.note, style: const TextStyle(height: 1.4))),
          ]),
        ),
      ),
    );
  }

  void _tap(Offset p) {
    MoonFeature? best;
    var bd = 24.0;
    for (final f in features) {
      if (f.minZoom > zf + 1) continue;
      final o = _toScreen(f.lon, f.lat);
      final d = (o - p).distance;
      if (d < bd) {
        bd = d;
        best = f;
      }
    }
    if (best != null) _showInfo(best);
  }

  Offset _toScreen(double lo, double la) {
    var dx = lo - lon;
    if (dx > 180) dx -= 360;
    if (dx < -180) dx += 360;
    return Offset(_size.width / 2 + dx * ppd, _size.height / 2 - (la - lat) * ppd);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mappa lunare'), actions: [
        IconButton(onPressed: _search, icon: const Icon(Icons.search)),
        IconButton(onPressed: () => setState(() => showLabels = !showLabels), icon: Icon(showLabels ? Icons.label : Icons.label_off)),
      ]),
      body: LayoutBuilder(builder: (context, c) {
        _size = Size(c.maxWidth, c.maxHeight);
        return Listener(
          onPointerSignal: (e) {
            if (e is PointerScrollEvent) setState(() => zf = (zf - e.scrollDelta.dy / 400).clamp(0.0, 7.4));
          },
          child: GestureDetector(
            onTapUp: (d) => _tap(d.localPosition),
            onScaleStart: (_) => _zf0 = zf,
            onScaleUpdate: (d) => setState(() {
              lon -= d.focalPointDelta.dx / ppd;
              lat = (lat + d.focalPointDelta.dy / ppd).clamp(-90.0, 90.0);
              if (lon > 180) lon -= 360;
              if (lon < -180) lon += 360;
              if (d.scale != 1) zf = (_zf0 + m.log(d.scale) / m.ln2).clamp(0.0, 7.4);
            }),
            child: CustomPaint(size: _size, painter: _MapPainter(this)),
          ),
        );
      }),
    );
  }
}

class _MapPainter extends CustomPainter {
  final _MoonMapScreenState s;
  _MapPainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF05070A));
    final tiles = MoonTiles.shared;
    final z = (s.zf + 0.35).floor().clamp(0, MoonTiles.maxZoom);
    final cols = 1 << (z + 1), rows = 1 << z;
    final tilePx = s.ppd * 360 / cols; // lato del tassello sullo schermo (gradi di lon per tassello = 360/cols)
    final tileDeg = 360 / cols;
    // gradi visibili
    final halfLon = size.width / 2 / s.ppd, halfLat = size.height / 2 / s.ppd;
    final x0 = ((s.lon - halfLon + 180) / tileDeg).floor(), x1 = ((s.lon + halfLon + 180) / tileDeg).floor();
    final y0 = ((90 - (s.lat + halfLat)) / tileDeg).floor().clamp(0, rows - 1);
    final y1 = ((90 - (s.lat - halfLat)) / tileDeg).floor().clamp(0, rows - 1);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var ty = y0; ty <= y1; ty++) {
      for (var tx = x0; tx <= x1; tx++) {
        final wx = ((tx % cols) + cols) % cols;
        final lonL = -180 + tx * tileDeg;
        final latT = 90 - ty * tileDeg;
        final dst = Rect.fromLTWH(size.width / 2 + (lonL - s.lon) * s.ppd, size.height / 2 - (latT - s.lat) * s.ppd, tilePx + 0.6, tilePx + 0.6);
        var drawn = false;
        final img = tiles.get(z, wx, ty);
        if (img != null) {
          canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst, paint);
          drawn = true;
        } else {
          tiles.request(z, wx, ty);
          // sostituto: tassello di livello inferiore ingrandito
          for (var up = 1; up <= z && !drawn; up++) {
            final pz = z - up;
            final px = wx >> up, py = ty >> up;
            final pimg = tiles.get(pz, px, py);
            if (pimg != null) {
              final f = 1 << up;
              final sw = pimg.width / f, sh = pimg.height / f;
              final sx = (wx - (px << up)) * sw, sy = (ty - (py << up)) * sh;
              canvas.drawImageRect(pimg, Rect.fromLTWH(sx, sy, sw, sh), dst, paint);
              drawn = true;
            }
          }
        }
        if (!drawn) canvas.drawRect(dst, Paint()..color = const Color(0xFF0B0F14));
      }
    }
    if (!s.showLabels) return;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    final placed = <Rect>[];
    var count = 0;
    for (final f in s.features) {
      if (count > 90) break;
      if (f.minZoom > s.zf + 0.6) continue;
      final o = s._toScreen(f.lon, f.lat);
      if (o.dx < -50 || o.dy < -20 || o.dx > size.width + 50 || o.dy > size.height + 20) continue;
      tp.text = TextSpan(
        text: f.display,
        style: TextStyle(
          color: f.kind == 'l' ? GT.brass : Colors.white,
          fontSize: f.kind == 'm' ? 14 : 11,
          fontWeight: f.kind == 'm' ? FontWeight.w600 : FontWeight.w400,
          shadows: const [Shadow(blurRadius: 3, color: Colors.black), Shadow(blurRadius: 6, color: Colors.black)],
        ),
      );
      tp.layout();
      final r = Rect.fromLTWH(o.dx - tp.width / 2, o.dy - tp.height / 2, tp.width, tp.height).inflate(2);
      if (placed.any((p) => p.overlaps(r))) continue;
      placed.add(r);
      count++;
      tp.paint(canvas, r.topLeft + const Offset(2, 2));
      if (f.kind == 'l') canvas.drawCircle(o, 3, Paint()..color = GT.brass);
    }
  }

  @override
  bool shouldRepaint(_MapPainter o) => true;
}
