import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Elenco dei file presenti nella cartella assets/art (le immagini non sono nel repository: le copia la build).
class ArtIndex {
  static Set<String>? _files;
  static Future<Set<String>> load() async {
    if (_files != null) return _files!;
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      _files = m.listAssets().where((a) => a.startsWith('assets/art/')).map((a) => a.substring('assets/art/'.length)).toSet();
    } catch (_) {
      _files = <String>{};
    }
    return _files!;
  }

  static bool has(String f) => _files?.contains(f) ?? false;
}

/// Immagini decodificate per il disegno sul planetario (con un limite di memoria).
class ArtCache extends ChangeNotifier {
  static final ArtCache shared = ArtCache();
  final _img = <String, ui.Image>{};
  final _loading = <String>{};
  final _order = <String>[];

  ui.Image? get(String file) {
    final i = _img[file];
    if (i != null) return i;
    if (!_loading.contains(file) && _loading.length < 4 && ArtIndex.has(file)) {
      _loading.add(file);
      _load(file);
    }
    return null;
  }

  Future<void> _load(String file) async {
    try {
      final data = await rootBundle.load('assets/art/$file');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final fr = await codec.getNextFrame();
      _img[file] = fr.image;
      _order.add(file);
      while (_order.length > 16) {
        _img.remove(_order.removeAt(0))?.dispose();
      }
    } catch (_) {}
    _loading.remove(file);
    notifyListeners();
  }
}

class ArtPlate {
  final String id;
  final double ra, dec, widthDeg, aspect, rotation;
  const ArtPlate(this.id, this.ra, this.dec, this.widthDeg, this.aspect, this.rotation);
  String get file => 'art_$id.png';
}

class AnchoredPlate {
  final String id, file;
  final List<(double, double, int)> anchors;
  const AnchoredPlate(this.id, this.file, this.anchors);
}

class ArtData {
  final List<ArtPlate> plates;
  final List<AnchoredPlate> hevelius;
  const ArtData(this.plates, this.hevelius);
  static ArtData? _c;
  static Future<ArtData> load() async {
    if (_c != null) return _c!;
    await ArtIndex.load();
    final j = jsonDecode(await rootBundle.loadString('assets/dati/art_tavole.json')) as List;
    final plates = [for (final p in j) ArtPlate(p[0] as String, (p[1] as num).toDouble(), (p[2] as num).toDouble(), (p[3] as num).toDouble(), (p[4] as num).toDouble(), (p[5] as num).toDouble())];
    final fab = await rootBundle.loadString('assets/dati/hevelius_art.fab');
    final hev = <AnchoredPlate>[];
    for (final line in const LineSplitter().convert(fab)) {
      final p = line.trim().split(RegExp(r'\s+'));
      if (p.length != 11 || p[0].startsWith('#')) continue;
      final n = [for (final x in p.sublist(2)) double.tryParse(x)];
      if (n.contains(null)) continue;
      hev.add(AnchoredPlate(p[0], 'hevplate_${p[1]}', [
        (n[0]!, n[1]!, n[2]!.toInt()),
        (n[3]!, n[4]!, n[5]!.toInt()),
        (n[6]!, n[7]!, n[8]!.toInt()),
      ]));
    }
    return _c = ArtData(plates, hev);
  }
}
