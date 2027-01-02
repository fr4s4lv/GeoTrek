import 'dart:math' as m;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/tiles.dart';

class MapProj {
  final double lat, lon, zoom;
  final Size size;
  const MapProj(this.lat, this.lon, this.zoom, this.size);
  Offset toScreen(double la, double lo) =>
      Offset(size.width / 2 + Merc.x(lo, zoom) - Merc.x(lon, zoom), size.height / 2 + Merc.y(la, zoom) - Merc.y(lat, zoom));
  (double, double) fromScreen(Offset o) =>
      (Merc.lat(Merc.y(lat, zoom) + o.dy - size.height / 2, zoom), Merc.lon(Merc.x(lon, zoom) + o.dx - size.width / 2, zoom));
}

class MapController extends ChangeNotifier {
  double lat, lon, zoom;
  MapController(this.lat, this.lon, this.zoom);
  void set(double la, double lo, double z) {
    lat = la;
    lon = lo;
    zoom = z;
    notifyListeners();
  }

  /// Inquadra un rettangolo di coordinate.
  void fit(double south, double west, double north, double east, Size size, {double pad = 40, double maxZoom = 17}) {
    if (size.width <= 0 || size.height <= 0) return;
    var z = maxZoom;
    while (z > 2) {
      final w = (Merc.x(east, z) - Merc.x(west, z)).abs();
      final h = (Merc.y(south, z) - Merc.y(north, z)).abs();
      if (w <= size.width - pad * 2 && h <= size.height - pad * 2) break;
      z -= 0.25;
    }
    set((south + north) / 2, (west + east) / 2, z);
  }
}

/// Mappa a tocchi e rotellina; le carte si scaricano quando servono e restano salvate.
class MapView extends StatefulWidget {
  final MapController controller;
  final MapLayerDef layer;
  final void Function(Canvas canvas, MapProj p)? paintOverlay;
  final void Function(MapProj p, double lat, double lon)? onTap;
  final void Function(MapProj p, double lat, double lon)? onLongPress;
  final ValueChanged<Size>? onSize;
  const MapView({super.key, required this.controller, required this.layer, this.paintOverlay, this.onTap, this.onLongPress, this.onSize});
  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  Size size = Size.zero;
  double _z0 = 0;
  double _gLat = 0, _gLon = 0;

  MapController get c => widget.controller;

  void _anchor(Offset focal, double z) {
    // tiene il punto geografico (gLat, gLon) sotto il dito
    final cx = Merc.x(_gLon, z) - (focal.dx - size.width / 2);
    final cy = Merc.y(_gLat, z) - (focal.dy - size.height / 2);
    c.set(Merc.lat(cy, z).clamp(-85.0, 85.0), Merc.lon(cx, z), z);
  }

  void _begin(Offset focal) {
    _z0 = c.zoom;
    final p = MapProj(c.lat, c.lon, c.zoom, size);
    final g = p.fromScreen(focal);
    _gLat = g.$1;
    _gLon = g.$2;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      size = Size(box.maxWidth, box.maxHeight);
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onSize?.call(size));
      return ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final maxZ = widget.layer.maxZoom;
          final z = c.zoom.floor().clamp(0, maxZ);
          final scale = m.pow(2, c.zoom - z).toDouble();
          final cx = Merc.x(c.lon, z.toDouble()), cy = Merc.y(c.lat, z.toDouble());
          final halfW = size.width / 2 / scale, halfH = size.height / 2 / scale;
          final n = 1 << z;
          final x0 = ((cx - halfW) / 256).floor(), x1 = ((cx + halfW) / 256).floor();
          final y0 = ((cy - halfH) / 256).floor().clamp(0, n - 1), y1 = ((cy + halfH) / 256).floor().clamp(0, n - 1);
          final tiles = <Widget>[];
          for (var tx = x0; tx <= x1; tx++) {
            for (var ty = y0; ty <= y1; ty++) {
              final wx = ((tx % n) + n) % n;
              tiles.add(Positioned(
                left: size.width / 2 + (tx * 256 - cx) * scale - 0.3,
                top: size.height / 2 + (ty * 256 - cy) * scale - 0.3,
                width: 256 * scale + 0.6,
                height: 256 * scale + 0.6,
                child: _Tile(key: ValueKey('${widget.layer.id}/$z/$wx/$ty'), layer: widget.layer, z: z, x: wx, y: ty),
              ));
            }
          }
          final proj = MapProj(c.lat, c.lon, c.zoom, size);
          return ClipRect(
            child: Listener(
              onPointerSignal: (e) {
                if (e is PointerScrollEvent) {
                  _begin(e.localPosition);
                  final nz = (c.zoom - e.scrollDelta.dy / 300).clamp(2.0, maxZ + 1.0);
                  _anchor(e.localPosition, nz);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (d) => _begin(d.localFocalPoint),
                onScaleUpdate: (d) {
                  final nz = (_z0 + m.log(d.scale) / m.ln2).clamp(2.0, maxZ + 1.0);
                  _anchor(d.localFocalPoint, nz);
                },
                onTapUp: (d) {
                  final g = proj.fromScreen(d.localPosition);
                  widget.onTap?.call(proj, g.$1, g.$2);
                },
                onLongPressStart: (d) {
                  final g = proj.fromScreen(d.localPosition);
                  widget.onLongPress?.call(proj, g.$1, g.$2);
                },
                onDoubleTapDown: (d) {
                  _begin(d.localPosition);
                  _anchor(d.localPosition, (c.zoom + 1).clamp(2.0, maxZ + 1.0));
                },
                onDoubleTap: () {},
                child: Stack(children: [
                  Positioned.fill(child: Container(color: const Color(0xFF1B2421))),
                  ...tiles,
                  if (widget.paintOverlay != null) Positioned.fill(child: CustomPaint(painter: _OverlayPainter(proj, widget.paintOverlay!))),
                  Positioned(
                    left: 6,
                    bottom: 4,
                    child: Text(widget.layer.credit, style: const TextStyle(fontSize: 9, color: Colors.black87, backgroundColor: Color(0xB3FFFFFF))),
                  ),
                ]),
              ),
            ),
          );
        },
      );
    });
  }
}

class _OverlayPainter extends CustomPainter {
  final MapProj p;
  final void Function(Canvas, MapProj) f;
  _OverlayPainter(this.p, this.f);
  @override
  void paint(Canvas canvas, Size size) => f(canvas, p);
  @override
  bool shouldRepaint(_OverlayPainter o) => true;
}

class _Tile extends StatefulWidget {
  final MapLayerDef layer;
  final int z, x, y;
  const _Tile({super.key, required this.layer, required this.z, required this.x, required this.y});
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  late Future<dynamic> f = TileCache.get(widget.layer, widget.z, widget.x, widget.y);
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: f,
        builder: (c, s) {
          final b = s.data;
          if (b == null) return const SizedBox.shrink();
          return Image.memory(b, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium);
        },
      );
}
