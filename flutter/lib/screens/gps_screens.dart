import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/fmt.dart';
import '../core/theme.dart';
import 'sky_common.dart';

Future<bool> _ensurePermission() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    return p != LocationPermission.denied && p != LocationPermission.deniedForever;
  } catch (_) {
    return false;
  }
}

class SpeedScreen extends StatefulWidget {
  const SpeedScreen({super.key});
  @override
  State<SpeedScreen> createState() => _SpeedScreenState();
}

class _SpeedScreenState extends State<SpeedScreen> {
  StreamSubscription<Position>? sub;
  double speed = 0, maxSpeed = 0, dist = 0, sumSpeed = 0;
  int samples = 0;
  Position? last;
  String? error;
  int unit = 0; // 0 km/h, 1 m/s, 2 nodi, 3 mph

  static const units = ['km/h', 'm/s', 'nodi', 'mph'];
  double conv(double ms) => [ms * 3.6, ms, ms * 3600 / 1852, ms * 2.2369363][unit];

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (!await _ensurePermission()) {
      setState(() => error = 'Posizione non disponibile: attivare il GPS e consentire l\'accesso.');
      return;
    }
    sub = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0)).listen((p) {
      setState(() {
        speed = p.speed < 0 ? 0 : p.speed;
        if (speed > maxSpeed) maxSpeed = speed;
        if (last != null) dist += Geolocator.distanceBetween(last!.latitude, last!.longitude, p.latitude, p.longitude);
        last = p;
        sumSpeed += speed;
        samples++;
      });
    }, onError: (_) => setState(() => error = 'Segnale di posizione non disponibile.'));
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => skyScaffold('Tachimetro', [
        if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!, style: const TextStyle(color: GT.signal))),
        Center(child: Text(fnum(conv(speed), 1), style: const TextStyle(fontSize: 88, fontWeight: FontWeight.w700, color: GT.brass))),
        Center(child: Text(units[unit], style: const TextStyle(fontSize: 22))),
        const SizedBox(height: 12),
        Center(
          child: SegmentedButton<int>(
            segments: [for (var i = 0; i < units.length; i++) ButtonSegment(value: i, label: Text(units[i]))],
            selected: {unit},
            onSelectionChanged: (s) => setState(() => unit = s.first),
          ),
        ),
        const SizedBox(height: 16),
        infoCard('Sessione', [
          kv('Velocità massima', '${fnum(conv(maxSpeed), 1)} ${units[unit]}'),
          kv('Velocità media', '${fnum(conv(samples == 0 ? 0 : sumSpeed / samples), 1)} ${units[unit]}'),
          kv('Distanza', dist >= 1000 ? '${fnum(dist / 1000, 2)} km' : '${fnum(dist, 0)} m'),
          if (last != null) kv('Precisione', '±${fnum(last!.accuracy, 0)} m'),
        ]),
        TextButton(
          onPressed: () => setState(() {
            maxSpeed = 0;
            dist = 0;
            sumSpeed = 0;
            samples = 0;
          }),
          child: const Text('Azzera la sessione'),
        ),
      ]);
}

class DistanceScreen extends StatefulWidget {
  const DistanceScreen({super.key});
  @override
  State<DistanceScreen> createState() => _DistanceScreenState();
}

class _DistanceScreenState extends State<DistanceScreen> {
  StreamSubscription<Position>? sub;
  bool running = false;
  double dist = 0;
  Position? last;
  DateTime? started;
  Duration elapsed = Duration.zero;
  Timer? timer;
  String? error;

  Future<void> _toggle() async {
    if (running) {
      sub?.cancel();
      timer?.cancel();
      setState(() => running = false);
      return;
    }
    if (!await _ensurePermission()) {
      setState(() => error = 'Posizione non disponibile: attivare il GPS e consentire l\'accesso.');
      return;
    }
    error = null;
    started = DateTime.now().subtract(elapsed);
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => elapsed = DateTime.now().difference(started!)));
    sub = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 3)).listen((p) {
      setState(() {
        if (last != null && p.accuracy < 40) dist += Geolocator.distanceBetween(last!.latitude, last!.longitude, p.latitude, p.longitude);
        last = p;
      });
    });
    setState(() => running = true);
  }

  @override
  void dispose() {
    sub?.cancel();
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = (dist / 0.75).round();
    return skyScaffold('Distanza', [
      if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!, style: const TextStyle(color: GT.signal))),
      Center(child: Text(dist >= 1000 ? fnum(dist / 1000, 2) : fnum(dist, 0), style: const TextStyle(fontSize: 80, fontWeight: FontWeight.w700, color: GT.brass))),
      Center(child: Text(dist >= 1000 ? 'chilometri' : 'metri', style: const TextStyle(fontSize: 20))),
      const SizedBox(height: 16),
      infoCard('Percorso', [
        kv('Tempo', '${two(elapsed.inHours)}:${two(elapsed.inMinutes % 60)}:${two(elapsed.inSeconds % 60)}'),
        kv('Velocità media', elapsed.inSeconds == 0 ? '–' : '${fnum(dist / elapsed.inSeconds * 3.6, 1)} km/h'),
        kv('Passi stimati (75 cm)', '$steps'),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _toggle,
            icon: Icon(running ? Icons.pause : Icons.play_arrow),
            label: Text(running ? 'Pausa' : (dist > 0 ? 'Riprendi' : 'Avvia')),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () {
            sub?.cancel();
            timer?.cancel();
            setState(() {
              running = false;
              dist = 0;
              last = null;
              elapsed = Duration.zero;
            });
          },
          child: const Text('Azzera'),
        ),
      ]),
    ]);
  }
}
