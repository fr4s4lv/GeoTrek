import 'dart:convert';
import 'dart:io';
import 'dart:math' as m;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'astro.dart';

class SkyPoint {
  final double ra, dec;
  const SkyPoint(this.ra, this.dec);
}

class SkyStar {
  final double ra, dec, mag, bv;
  final double vx, vy, vz; // vettore equatoriale unitario (J2000, senza precessione)
  SkyStar(this.ra, this.dec, this.mag, this.bv)
      : vx = m.cos(dec * rad) * m.cos(ra * rad),
        vy = m.cos(dec * rad) * m.sin(ra * rad),
        vz = m.sin(dec * rad);
}

class SkySnapshot {
  List<SkyStar> stars = [];
  List<List<SkyPoint>> constellationLines = [];
  List<List<SkyPoint>> milkyWay = [];
  Map<int, SkyPoint> hip = {}; // posizione per numero Hipparcos (ancoraggio delle immagini)
  bool get isEmpty => stars.isEmpty;
}

/// Scarica (una volta) e legge i cataloghi d3-celestial, come nell'app iOS.
class SkyDataLoader extends ChangeNotifier {
  static final SkyDataLoader shared = SkyDataLoader();
  static const _bases = [
    'https://cdn.jsdelivr.net/npm/d3-celestial@0.7.35/data/',
    'https://raw.githubusercontent.com/ofrohn/d3-celestial/master/data/',
  ];
  static const _files = ['stars.6.json', 'constellations.lines.json', 'mw.json'];

  SkySnapshot snapshot = SkySnapshot();
  String? status;
  bool busy = false;
  bool _started = false;

  Future<Directory> _folder() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/Sky');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<void> bootstrap() async {
    if (_started) return;
    _started = true;
    final dir = await _folder();
    if (!await File('${dir.path}/stars.6.json').exists()) {
      await download(dir);
    } else {
      await _reload(dir);
    }
  }

  Future<void> download([Directory? d]) async {
    final dir = d ?? await _folder();
    busy = true;
    status = 'Scarico il catalogo delle stelle…';
    notifyListeners();
    final failed = <String>[];
    for (final name in _files) {
      var ok = false;
      for (final base in _bases) {
        if (ok) break;
        try {
          final r = await http.get(Uri.parse(base + name)).timeout(const Duration(seconds: 60));
          if (r.statusCode == 200) {
            await File('${dir.path}/$name').writeAsBytes(r.bodyBytes);
            ok = true;
          }
        } catch (_) {}
      }
      if (!ok) failed.add(name);
    }
    await _reload(dir);
    busy = false;
    status = failed.contains('stars.6.json')
        ? 'Catalogo non scaricato: serve Internet.'
        : (failed.isEmpty ? null : 'Alcuni file non sono stati scaricati (${failed.join(', ')}).');
    notifyListeners();
  }

  Future<void> _reload(Directory dir) async {
    snapshot = await compute(_parse, dir.path);
    notifyListeners();
  }
}

// ---- lettura GeoJSON (in un isolate) ----

double? _num(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

SkyPoint? _point(dynamic c) {
  if (c is! List || c.length < 2) return null;
  final lon = _num(c[0]), lat = _num(c[1]);
  if (lon == null || lat == null) return null;
  return SkyPoint(lon < 0 ? lon + 360 : lon, lat);
}

List<SkyPoint> _line(dynamic any) {
  if (any is! List) return [];
  return [for (final p in any) if (_point(p) != null) _point(p)!];
}

List<dynamic> _features(String path) {
  final f = File(path);
  if (!f.existsSync()) return [];
  final j = jsonDecode(f.readAsStringSync());
  return (j is Map && j['features'] is List) ? j['features'] as List : [];
}

SkySnapshot _parse(String dir) {
  final snap = SkySnapshot();
  final stars = <SkyStar>[];
  for (final f in _features('$dir/stars.6.json')) {
    final props = (f['properties'] ?? {}) as Map;
    final mag = _num(props['mag']);
    final p = _point((f['geometry'] ?? {})['coordinates']);
    if (mag == null || p == null) continue;
    stars.add(SkyStar(p.ra, p.dec, mag, _num(props['bv']) ?? 0.6));
    final id = _num(f['id']);
    if (id != null) snap.hip[id.toInt()] = p;
  }
  stars.sort((a, b) => a.mag.compareTo(b.mag));
  snap.stars = stars;

  for (final f in _features('$dir/constellations.lines.json')) {
    final g = (f['geometry'] ?? {}) as Map;
    final c = g['coordinates'];
    if (g['type'] == 'MultiLineString' && c is List) {
      for (final l in c) {
        final pts = _line(l);
        if (pts.length > 1) snap.constellationLines.add(pts);
      }
    } else if (g['type'] == 'LineString') {
      final pts = _line(c);
      if (pts.length > 1) snap.constellationLines.add(pts);
    }
  }

  for (final f in _features('$dir/mw.json')) {
    final g = (f['geometry'] ?? {}) as Map;
    final c = g['coordinates'];
    if (c is! List) continue;
    if (g['type'] == 'Polygon') {
      for (final r in c) {
        final pts = _line(r);
        if (pts.length > 2) snap.milkyWay.add(pts);
      }
    } else if (g['type'] == 'MultiPolygon') {
      for (final poly in c) {
        if (poly is! List) continue;
        for (final r in poly) {
          final pts = _line(r);
          if (pts.length > 2) snap.milkyWay.add(pts);
        }
      }
    }
  }
  return snap;
}
