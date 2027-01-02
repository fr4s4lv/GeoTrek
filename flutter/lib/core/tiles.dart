import 'dart:async';
import 'dart:io';
import 'dart:math' as m;
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Proiezione Web Mercator (pixel da 256 a ogni livello di zoom).
class Merc {
  static double size(double z) => 256 * m.pow(2, z).toDouble();
  static double x(double lon, double z) => (lon + 180) / 360 * size(z);
  static double y(double lat, double z) {
    final s = m.sin(lat.clamp(-85.05, 85.05) * m.pi / 180);
    return (0.5 - m.log((1 + s) / (1 - s)) / (4 * m.pi)) * size(z);
  }

  static double lon(double px, double z) => px / size(z) * 360 - 180;
  static double lat(double py, double z) {
    final n = m.pi - 2 * m.pi * py / size(z);
    return 180 / m.pi * m.atan(0.5 * (m.exp(n) - m.exp(-n)));
  }
}

class MapLayerDef {
  final String id, name, url, credit;
  final int maxZoom;
  const MapLayerDef(this.id, this.name, this.url, this.credit, this.maxZoom);
}

const mapLayers = [
  MapLayerDef('osm', 'Stradale', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', '© OpenStreetMap contributors', 19),
  MapLayerDef('topo', 'Escursionistica', 'https://tile.opentopomap.org/{z}/{x}/{y}.png', '© OpenStreetMap, SRTM · © OpenTopoMap (CC-BY-SA)', 17),
];

/// Carte salvate sul dispositivo: ogni riquadro visto o scaricato resta disponibile senza rete.
class TileCache {
  static Directory? _root;
  static final _mem = <String, Uint8List>{};
  static final _busy = <String, Future<Uint8List?>>{};

  static Future<Directory> root() async {
    if (_root != null) return _root!;
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}tiles');
    if (!await d.exists()) await d.create(recursive: true);
    return _root = d;
  }

  static Future<File> _file(MapLayerDef l, int z, int x, int y) async {
    final r = await root();
    final s = Platform.pathSeparator;
    return File('${r.path}$s${l.id}$s$z$s$x$s$y.png');
  }

  static Future<bool> has(MapLayerDef l, int z, int x, int y) async => (await _file(l, z, x, y)).exists();

  /// Riquadro dalla memoria, dal disco o (se [network]) da internet.
  static Future<Uint8List?> get(MapLayerDef l, int z, int x, int y, {bool network = true}) {
    final key = '${l.id}/$z/$x/$y';
    final hit = _mem[key];
    if (hit != null) return Future.value(hit);
    return _busy[key] ??= _load(l, z, x, y, key, network).whenComplete(() => _busy.remove(key));
  }

  static Future<Uint8List?> _load(MapLayerDef l, int z, int x, int y, String key, bool network) async {
    try {
      final f = await _file(l, z, x, y);
      if (await f.exists()) {
        final b = await f.readAsBytes();
        _remember(key, b);
        return b;
      }
      if (!network) return null;
      final url = l.url.replaceAll('{z}', '$z').replaceAll('{x}', '$x').replaceAll('{y}', '$y');
      final r = await http.get(Uri.parse(url), headers: {'User-Agent': 'GeoTrek/1.0 (app personale)'}).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
      await f.parent.create(recursive: true);
      await f.writeAsBytes(r.bodyBytes);
      _remember(key, r.bodyBytes);
      return r.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  static void _remember(String key, Uint8List b) {
    if (_mem.length > 300) _mem.remove(_mem.keys.first);
    _mem[key] = b;
  }

  /// Numero di riquadri che coprono l'area ai livelli indicati.
  static int count(double south, double west, double north, double east, int zmin, int zmax) {
    var n = 0;
    for (var z = zmin; z <= zmax; z++) {
      final r = range(south, west, north, east, z);
      n += (r.$2 - r.$1 + 1) * (r.$4 - r.$3 + 1);
    }
    return n;
  }

  /// (x0, x1, y0, y1)
  static (int, int, int, int) range(double south, double west, double north, double east, int z) {
    final max = (1 << z) - 1;
    int c(double v) => v.floor().clamp(0, max);
    return (c(Merc.x(west, z.toDouble()) / 256), c(Merc.x(east, z.toDouble()) / 256), c(Merc.y(north, z.toDouble()) / 256), c(Merc.y(south, z.toDouble()) / 256));
  }

  /// Scarica l'area; [onProgress] riceve (fatti, totali). Si ferma se [cancelled] diventa vero.
  static Future<int> download(MapLayerDef l, double south, double west, double north, double east, int zmin, int zmax,
      {void Function(int done, int total)? onProgress, bool Function()? cancelled}) async {
    final jobs = <(int, int, int)>[];
    for (var z = zmin; z <= zmax; z++) {
      final r = range(south, west, north, east, z);
      for (var x = r.$1; x <= r.$2; x++) {
        for (var y = r.$3; y <= r.$4; y++) {
          jobs.add((z, x, y));
        }
      }
    }
    var done = 0, ok = 0;
    Future<void> worker() async {
      while (jobs.isNotEmpty) {
        if (cancelled?.call() ?? false) return;
        final j = jobs.removeLast();
        final had = await has(l, j.$1, j.$2, j.$3);
        final b = await get(l, j.$1, j.$2, j.$3);
        if (b != null) ok++;
        done++;
        onProgress?.call(done, done + jobs.length);
        if (!had) await Future.delayed(const Duration(milliseconds: 60));
      }
    }

    final total = jobs.length;
    onProgress?.call(0, total);
    await Future.wait([worker(), worker()]);
    return ok;
  }

  static Future<int> sizeBytes() async {
    try {
      var n = 0;
      await for (final e in (await root()).list(recursive: true)) {
        if (e is File) n += await e.length();
      }
      return n;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> clear() async {
    _mem.clear();
    try {
      final r = await root();
      if (await r.exists()) await r.delete(recursive: true);
      _root = null;
    } catch (_) {}
  }
}
