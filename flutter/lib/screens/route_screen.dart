import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/geo.dart';
import '../core/home_sensors.dart';
import '../core/scope.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/dials.dart';

/// Rotta: si sceglie una direzione (in gradi) o un punto salvato e la bussola dice di quanto girare.
class RouteScreen extends StatefulWidget {
  const RouteScreen({super.key});
  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen> {
  HomeSensors? hs;
  double? target; // gradi dal nord scelto
  SavedPlace? place;
  bool onCourse = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final t = p.getDouble('routeAzimuth');
      if (t != null && mounted) setState(() => target = t);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (hs == null) {
      final s = AppScope.of(context);
      hs = HomeSensors(s.caps, s.place)..init();
    }
  }

  @override
  void dispose() {
    hs?.dispose();
    super.dispose();
  }

  Future<void> _set(double? v, {SavedPlace? p}) async {
    setState(() {
      target = v;
      place = p;
    });
    final sp = await SharedPreferences.getInstance();
    v == null ? sp.remove('routeAzimuth') : sp.setDouble('routeAzimuth', v);
  }

  double? _current() {
    final s = AppScope.of(context);
    if (place != null) return bearingDeg(s.place.lat, s.place.lon, place!.lat, place!.lon);
    return target;
  }

  Future<void> _ask() async {
    final c = TextEditingController(text: target == null ? '' : target!.round().toString());
    final v = await showDialog<double>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Direzione da seguire'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Gradi (0–360)', helperText: '0 = nord, 90 = est, 180 = sud, 270 = ovest'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              final x = double.tryParse(c.text.replaceAll(',', '.'));
              Navigator.pop(d, x == null ? null : ((x % 360) + 360) % 360);
            },
            child: const Text('Imposta'),
          ),
        ],
      ),
    );
    if (v != null) _set(v);
  }

  Future<void> _pickPlace() async {
    final s = AppScope.of(context);
    if (s.store.places.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nessun punto salvato')));
      return;
    }
    final sp = await showModalBottomSheet<SavedPlace>(
      context: context,
      backgroundColor: GT.ink,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final p in s.store.places)
            ListTile(
              leading: const Icon(Icons.place, color: GT.brass),
              title: Text(p.name),
              subtitle: Text(distText(distanceM(s.place.lat, s.place.lon, p.lat, p.lon))),
              onTap: () => Navigator.pop(c, p),
            ),
        ]),
      ),
    );
    if (sp != null) _set(bearingDeg(s.place.lat, s.place.lon, sp.lat, sp.lon), p: sp);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final h = hs!;
    return ListenableBuilder(
      listenable: Listenable.merge([h, s.place]),
      builder: (context, _) {
        final t = _current();
        final ok = s.caps.accelerometer && s.caps.magnetometer;
        double? diff;
        if (t != null && h.hasHeading) diff = ((t - h.heading + 540) % 360) - 180;
        final on = diff != null && diff.abs() <= 5;
        if (on && !onCourse) HapticFeedback.mediumImpact();
        onCourse = on;
        String guide;
        if (!ok) {
          guide = 'Sensore non disponibile';
        } else if (t == null) {
          guide = 'Scegliere una direzione o un punto';
        } else if (diff == null) {
          guide = 'Cerco la direzione…';
        } else if (on) {
          guide = 'Sei sulla rotta';
        } else {
          guide = diff > 0 ? 'Gira a destra di ${diff.round()}°' : 'Gira a sinistra di ${(-diff).round()}°';
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Rotta')),
          body: Container(
            decoration: GT.background,
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Stack(children: [
                          Positioned.fill(child: CustomPaint(painter: CompassPainter(CompassStyle.classic, h.headingUnwrapped))),
                          if (t != null) Positioned.fill(child: CustomPaint(painter: _TargetPainter(t - h.headingUnwrapped, on))),
                        ]),
                      ),
                    ),
                  ),
                  Text(h.hasHeading ? '${h.heading.round() % 360}° ${cardinal8(h.heading)}' : '–', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w600)),
                  Text(guide, style: TextStyle(fontSize: 20, color: on ? GT.teal : GT.brass, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  if (t != null)
                    Text(
                      place != null
                          ? '${place!.name}: rotta ${t.round()}° ${cardinal8(t)} · ${distText(distanceM(s.place.lat, s.place.lon, place!.lat, place!.lon))}'
                          : 'Rotta ${t.round()}° ${cardinal8(t)}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${h.trueNorth ? 'Nord geografico' : 'Nord magnetico'} · declinazione ${h.declination >= 0 ? '+' : '−'}${h.declination.abs().toStringAsFixed(1).replaceAll('.', ',')}°',
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                  SwitchListTile(
                    dense: true,
                    title: const Text('Usa il nord geografico'),
                    value: h.trueNorth,
                    onChanged: h.setTrueNorth,
                  ),
                  Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                    FilledButton.icon(onPressed: _ask, icon: const Icon(Icons.edit), label: const Text('Gradi…')),
                    FilledButton.tonalIcon(
                      onPressed: h.hasHeading ? () => _set(h.heading) : null,
                      icon: const Icon(Icons.flag),
                      label: const Text('Direzione attuale'),
                    ),
                    FilledButton.tonalIcon(onPressed: _pickPlace, icon: const Icon(Icons.place), label: const Text('Verso un punto')),
                    if (t != null) OutlinedButton.icon(onPressed: () => _set(null), icon: const Icon(Icons.close), label: const Text('Togli')),
                  ]),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

String cardinal8(double a) => const ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'][((a % 360 + 360) % 360 + 22.5) ~/ 45 % 8];

/// Freccia sul bordo dello strumento, verso la rotta scelta (0° = in alto).
class _TargetPainter extends CustomPainter {
  final double relDeg;
  final bool on;
  _TargetPainter(this.relDeg, this.on);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(relDeg * m.pi / 180);
    final col = on ? GT.teal : const Color(0xFFFFB020);
    final line = Paint()..color = col.withOpacity(0.85)..strokeWidth = 3..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, -r * 0.18), Offset(0, -r * 0.72), line);
    final tri = Path()
      ..moveTo(0, -r * 1.0)
      ..lineTo(-r * 0.075, -r * 0.82)
      ..lineTo(r * 0.075, -r * 0.82)
      ..close();
    canvas.drawPath(tri, Paint()..color = col);
    canvas.drawPath(tri, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = Colors.black87);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TargetPainter o) => true;
}
