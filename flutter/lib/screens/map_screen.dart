import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/geo.dart';
import '../core/scope.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../core/tiles.dart';
import '../widgets/map_view.dart';
import 'places_screens.dart';

/// Mappa con posizione, punti salvati e percorsi; le carte si possono salvare per usarle senza rete.
class MapScreen extends StatefulWidget {
  final Track? track;
  const MapScreen({super.key, this.track});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late MapController mc;
  MapLayerDef layer = mapLayers[0];
  bool showTracks = true, showPlaces = true, fitted = false;
  Size size = Size.zero;

  @override
  void initState() {
    super.initState();
    mc = MapController(0, 0, 14);
    SharedPreferences.getInstance().then((p) {
      final id = p.getString('mapLayer');
      if (id != null && mounted) setState(() => layer = mapLayers.firstWhere((l) => l.id == id, orElse: () => mapLayers[0]));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!fitted) {
      final p = AppScope.of(context).place;
      mc.set(p.lat, p.lon, 14);
    }
  }

  @override
  void dispose() {
    mc.dispose();
    super.dispose();
  }

  void _fitTrack(Track t) {
    if (t.points.isEmpty || size.isEmpty) return;
    var s = 90.0, w = 180.0, n = -90.0, e = -180.0;
    for (final p in t.points) {
      s = m.min(s, p.lat);
      n = m.max(n, p.lat);
      w = m.min(w, p.lon);
      e = m.max(e, p.lon);
    }
    mc.fit(s, w, n, e, size, maxZoom: layer.maxZoom - 1.0);
    fitted = true;
  }

  void _paint(Canvas canvas, MapProj pr) {
    final s = AppScope.of(context);
    final place = s.place;
    if (showTracks) {
      final list = widget.track != null ? [widget.track!] : s.store.tracks;
      for (final t in list) {
        if (t.points.length < 2) continue;
        final path = Path();
        for (var i = 0; i < t.points.length; i++) {
          final o = pr.toScreen(t.points[i].lat, t.points[i].lon);
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = Colors.white.withOpacity(0.8)..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
        canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = widget.track == t || widget.track == null ? const Color(0xFFD9422E) : GT.brass..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
        canvas.drawCircle(pr.toScreen(t.points.first.lat, t.points.first.lon), 6, Paint()..color = GT.teal);
        canvas.drawCircle(pr.toScreen(t.points.last.lat, t.points.last.lon), 6, Paint()..color = Colors.black87);
      }
    }
    if (showPlaces) {
      for (final sp in s.store.places) {
        final o = pr.toScreen(sp.lat, sp.lon);
        final pin = Path()..moveTo(o.dx, o.dy)..lineTo(o.dx - 8, o.dy - 16)..arcToPoint(Offset(o.dx + 8, o.dy - 16), radius: const Radius.circular(8.5), clockwise: true)..close();
        canvas.drawPath(pin, Paint()..color = GT.brass);
        canvas.drawPath(pin, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = Colors.black87);
        canvas.drawCircle(Offset(o.dx, o.dy - 16), 3, Paint()..color = Colors.black87);
        if (pr.zoom >= 12) {
          final tp = TextPainter(
            text: TextSpan(text: sp.name, style: const TextStyle(fontSize: 11, color: Colors.black, backgroundColor: Color(0xCCFFFFFF))),
            textDirection: TextDirection.ltr,
            maxLines: 1,
            ellipsis: '…',
          )..layout(maxWidth: 140);
          tp.paint(canvas, Offset(o.dx - tp.width / 2, o.dy + 2));
        }
      }
    }
    final me = pr.toScreen(place.lat, place.lon);
    if (place.accuracy != null && !place.manual) {
      final mpp = 40075016.686 * m.cos(place.lat * m.pi / 180) / Merc.size(pr.zoom);
      final r = (place.accuracy! / mpp).clamp(6.0, 400.0);
      canvas.drawCircle(me, r, Paint()..color = const Color(0x332F80ED));
      canvas.drawCircle(me, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0x882F80ED));
    }
    canvas.drawCircle(me, 9, Paint()..color = Colors.white);
    canvas.drawCircle(me, 6.5, Paint()..color = const Color(0xFF2F80ED));
  }

  void _tap(MapProj pr, double lat, double lon) {
    final s = AppScope.of(context);
    final at = pr.toScreen(lat, lon);
    SavedPlace? best;
    var bd = 30.0;
    for (final sp in s.store.places) {
      final o = pr.toScreen(sp.lat, sp.lon);
      final d = (Offset(o.dx, o.dy - 10) - at).distance;
      if (d < bd) {
        bd = d;
        best = sp;
      }
    }
    if (best == null) return;
    final sp = best;
    final me = s.place;
    showModalBottomSheet(
      context: context,
      backgroundColor: GT.ink,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sp.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            if (sp.note.isNotEmpty) Text(sp.note, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 4),
            Text('${distText(distanceM(me.lat, me.lon, sp.lat, sp.lon))} da qui · ${sp.lat.toStringAsFixed(5)}, ${sp.lon.toStringAsFixed(5)}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(c);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => FindScreen(target: sp)));
              },
              icon: const Icon(Icons.explore),
              label: const Text('Ritrova questo punto'),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _longPress(MapProj pr, double lat, double lon) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Salva punto qui'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}', style: const TextStyle(fontSize: 12, color: Colors.white60)),
          TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Nome')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Salva')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final s = AppScope.of(context);
    s.store.places.insert(0, SavedPlace(c.text.trim().isEmpty ? 'Punto sulla mappa' : c.text.trim(), '', lat, lon, 0, DateTime.now()));
    await s.store.save();
    setState(() {});
  }

  Future<void> _download() async {
    final pr = MapProj(mc.lat, mc.lon, mc.zoom, size);
    final nw = pr.fromScreen(Offset.zero), se = pr.fromScreen(Offset(size.width, size.height));
    final north = nw.$1, west = nw.$2, south = se.$1, east = se.$2;
    final zmin = mc.zoom.floor().clamp(3, layer.maxZoom);
    var zmax = (zmin + 3).clamp(zmin, layer.maxZoom);
    const cap = 2500;
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: GT.ink,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final n = TileCache.count(south, west, north, east, zmin, zmax);
        final mb = n * (layer.id == 'topo' ? 0.03 : 0.02);
        final over = n > cap;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Salva questa zona per usarla senza rete', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('Carta «${layer.name}» dell\'area che vedi ora, dal dettaglio attuale (livello $zmin) fino al livello $zmax.', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              Slider(
                value: zmax.toDouble(),
                min: zmin.toDouble(),
                max: layer.maxZoom.toDouble(),
                divisions: (layer.maxZoom - zmin) == 0 ? null : layer.maxZoom - zmin,
                label: 'livello $zmax',
                onChanged: (v) => set(() => zmax = v.round()),
              ),
              Text('$n riquadri · circa ${mb.toStringAsFixed(mb < 10 ? 1 : 0).replaceAll('.', ',')} MB', style: TextStyle(color: over ? GT.signal : Colors.white)),
              if (over) const Text('Zona troppo grande: avvicinare la mappa o ridurre il dettaglio (massimo 2500 riquadri per volta).', style: TextStyle(color: GT.signal, fontSize: 12)),
              const SizedBox(height: 4),
              const Text('Uso personale: i server delle carte accettano solo richieste contenute.', style: TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: over
                    ? null
                    : () {
                        Navigator.pop(c);
                        _runDownload(south, west, north, east, zmin, zmax);
                      },
                icon: const Icon(Icons.download),
                label: const Text('Scarica'),
              ),
            ]),
          ),
        );
      }),
    );
  }

  Future<void> _runDownload(double s, double w, double n, double e, int zmin, int zmax) async {
    var cancel = false;
    final prog = ValueNotifier<(int, int)>((0, 1));
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        title: const Text('Scarico la mappa…'),
        content: ValueListenableBuilder<(int, int)>(
          valueListenable: prog,
          builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: v.$2 == 0 ? 0 : v.$1 / v.$2),
            const SizedBox(height: 8),
            Text('${v.$1} di ${v.$2}'),
          ]),
        ),
        actions: [TextButton(onPressed: () => cancel = true, child: const Text('Interrompi'))],
      ),
    );
    final ok = await TileCache.download(layer, s, w, n, e, zmin, zmax, onProgress: (a, b) => prog.value = (a, b), cancelled: () => cancel);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(cancel ? 'Scarico interrotto: $ok riquadri salvati' : 'Zona salvata: $ok riquadri')));
  }

  Future<void> _cache() async {
    final bytes = await TileCache.sizeBytes();
    if (!mounted) return;
    final mb = bytes / 1048576;
    final clear = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Mappe salvate'),
        content: Text('Occupano ${mb.toStringAsFixed(1).replaceAll('.', ',')} MB sul dispositivo. Le zone già viste restano disponibili anche senza rete.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Chiudi')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Cancella tutto', style: TextStyle(color: GT.signal))),
        ],
      ),
    );
    if (clear == true) {
      await TileCache.clear();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.place, s.store]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(widget.track?.name ?? 'Mappa'),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'dl') {
                  _download();
                } else if (v == 'cache') {
                  _cache();
                } else if (v == 'tracks') {
                  setState(() => showTracks = !showTracks);
                } else if (v == 'places') {
                  setState(() => showPlaces = !showPlaces);
                } else {
                  final l = mapLayers.firstWhere((l) => l.id == v);
                  setState(() => layer = l);
                  (await SharedPreferences.getInstance()).setString('mapLayer', l.id);
                }
              },
              itemBuilder: (c) => [
                for (final l in mapLayers) CheckedPopupMenuItem(value: l.id, checked: layer.id == l.id, child: Text('Carta ${l.name.toLowerCase()}')),
                const PopupMenuDivider(),
                CheckedPopupMenuItem(value: 'tracks', checked: showTracks, child: const Text('Percorsi')),
                CheckedPopupMenuItem(value: 'places', checked: showPlaces, child: const Text('Punti salvati')),
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'dl', child: Text('Salva questa zona offline…')),
                const PopupMenuItem(value: 'cache', child: Text('Mappe salvate…')),
              ],
            ),
          ],
        ),
        body: Stack(children: [
          MapView(
            controller: mc,
            layer: layer,
            paintOverlay: _paint,
            onTap: _tap,
            onLongPress: _longPress,
            onSize: (sz) {
              size = sz;
              if (!fitted && widget.track != null) {
                _fitTrack(widget.track!);
              }
            },
          ),
          Positioned(
            right: 12,
            bottom: 34,
            child: Column(children: [
              _btn(Icons.add, () => mc.set(mc.lat, mc.lon, (mc.zoom + 1).clamp(2.0, layer.maxZoom + 1.0))),
              const SizedBox(height: 8),
              _btn(Icons.remove, () => mc.set(mc.lat, mc.lon, (mc.zoom - 1).clamp(2.0, layer.maxZoom + 1.0))),
              const SizedBox(height: 8),
              _btn(Icons.my_location, () => mc.set(s.place.lat, s.place.lon, mc.zoom < 13 ? 15 : mc.zoom)),
              if (widget.track != null) ...[const SizedBox(height: 8), _btn(Icons.route, () => _fitTrack(widget.track!))],
            ]),
          ),
          const Positioned(
            left: 12,
            top: 10,
            child: Text('Tieni premuto per salvare un punto', style: TextStyle(fontSize: 11, color: Colors.black87, backgroundColor: Color(0xB3FFFFFF))),
          ),
        ]),
      ),
    );
  }

  Widget _btn(IconData i, VoidCallback f) => Material(
        color: GT.ink.withOpacity(0.9),
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: f, child: Padding(padding: const EdgeInsets.all(11), child: Icon(i, size: 22, color: GT.paper))),
      );
}
