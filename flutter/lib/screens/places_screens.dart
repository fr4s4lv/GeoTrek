import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'settings_screen.dart' show keepAwakePref;
import 'package:sensors_plus/sensors_plus.dart';
import '../core/compass.dart';
import '../core/coords.dart';
import '../core/fmt.dart';
import '../core/geo.dart';
import '../core/scope.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../core/gpx_io.dart';
import '../core/track_stats.dart';
import '../widgets/profile_chart.dart';
import 'map_screen.dart';
import 'sky_common.dart';

String fullDate(DateTime d) => '${d.day}/${two(d.month)}/${d.year} ${hm(d)}';

void _toast(BuildContext c, String t) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t), duration: const Duration(milliseconds: 1400)));

/// Salva la posizione attuale chiedendo nome e nota.
Future<void> savePlaceDialog(BuildContext context) async {
  final s = AppScope.of(context);
  final name = TextEditingController(text: 'Punto ${s.store.places.length + 1}');
  final note = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Salva posizione'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nome')),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Nota (facoltativa)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salva')),
      ],
    ),
  );
  if (ok != true) return;
  s.store.places.insert(0, SavedPlace(name.text.trim().isEmpty ? 'Punto' : name.text.trim(), note.text.trim(), s.place.lat, s.place.lon, s.place.alt, DateTime.now()));
  await s.store.save();
  if (context.mounted) _toast(context, 'Posizione salvata');
}

Future<void> recordLog(BuildContext context, {double? pressure}) async {
  final s = AppScope.of(context);
  s.store.log.insert(0, LogEntry(s.place.lat, s.place.lon, s.place.alt, pressure, '', DateTime.now()));
  await s.store.save();
  if (context.mounted) _toast(context, 'Rilevazione registrata');
}

class PlacesScreen extends StatelessWidget {
  const PlacesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.store, s.place]),
      builder: (context, _) {
        final list = s.store.places;
        return Scaffold(
          appBar: AppBar(title: const Text('Punti salvati')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => savePlaceDialog(context),
            icon: const Icon(Icons.add_location_alt),
            label: const Text('Salva posizione'),
          ),
          body: Container(
            decoration: GT.background,
            child: list.isEmpty
                ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Nessun punto salvato. Tocca «Salva posizione» per segnare un punto e ritrovarlo più tardi.', textAlign: TextAlign.center)))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                    itemCount: list.length,
                    itemBuilder: (c, i) {
                      final p = list[i];
                      final d = distanceM(s.place.lat, s.place.lon, p.lat, p.lon);
                      return Dismissible(
                        key: ObjectKey(p),
                        direction: DismissDirection.endToStart,
                        background: Container(color: GT.signal, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete)),
                        onDismissed: (_) {
                          s.store.places.remove(p);
                          s.store.save();
                        },
                        child: Card(
                          child: ListTile(
                            leading: const Icon(Icons.place, color: GT.brass),
                            title: Text(p.name),
                            subtitle: Text('${distText(d)} verso ${cardinal(bearingDeg(s.place.lat, s.place.lon, p.lat, p.lon))} · ${fullDate(p.date)}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaceDetail(p))),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class PlaceDetail extends StatelessWidget {
  final SavedPlace p;
  const PlaceDetail(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final d = distanceM(s.place.lat, s.place.lon, p.lat, p.lon);
    final diff = p.alt - s.place.alt;
    return skyScaffold(p.name, [
      infoCard('Dal luogo attuale', [
        kv('Distanza', distText(d)),
        kv('Direzione', '${deg(bearingDeg(s.place.lat, s.place.lon, p.lat, p.lon), 0)} ${cardinal(bearingDeg(s.place.lat, s.place.lon, p.lat, p.lon))}'),
        kv('Dislivello', diff.abs() < 1 ? 'alla stessa quota' : '${diff.abs().round()} m ${diff > 0 ? 'più in alto' : 'più in basso'}'),
      ]),
      const SizedBox(height: 12),
      infoCard('Punto', [
        if (p.note.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(p.note)),
        kv('Latitudine', '${p.lat.toStringAsFixed(6)}°'),
        kv('Longitudine', '${p.lon.toStringAsFixed(6)}°'),
        kv('Quota', '${p.alt.round()} m'),
        kv('UTM', utmString(p.lat, p.lon)),
        kv('Plus Code', plusCode(p.lat, p.lon)),
        kv('Salvato il', fullDate(p.date)),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FindScreen(target: p))),
          icon: const Icon(Icons.navigation),
          label: const Text('Ritrova'),
        ),
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: '${p.lat.toStringAsFixed(6)}, ${p.lon.toStringAsFixed(6)}'));
            _toast(context, 'Coordinate copiate');
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copia coordinate'),
        ),
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: mapsLink(p.lat, p.lon)));
            _toast(context, 'Link alla mappa copiato');
          },
          icon: const Icon(Icons.map),
          label: const Text('Copia link mappa'),
        ),
      ]),
    ]);
  }
}

/// Ritrova: freccia verso il punto (con bussola se c'è) e distanza.
class FindScreen extends StatefulWidget {
  final SavedPlace? target;
  const FindScreen({super.key, this.target});
  @override
  State<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends State<FindScreen> {
  SavedPlace? target;
  Track? route; // percorso da ripercorrere a ritroso
  List<TrackPoint> path = [];
  List<double> pathCum = [];
  int ri = 0;
  bool awake = false;

  void _startRoute(Track t, double la, double lo) {
    path = t.points.reversed.toList();
    pathCum = List.filled(path.length, 0);
    for (var i = 1; i < path.length; i++) {
      pathCum[i] = pathCum[i - 1] + distanceM(path[i - 1].lat, path[i - 1].lon, path[i].lat, path[i].lon);
    }
    var best = 0;
    var bd = double.infinity;
    for (var i = 0; i < path.length; i++) {
      final d = distanceM(la, lo, path[i].lat, path[i].lon);
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    ri = best;
    route = t;
  }

  void _advance(double la, double lo) {
    if (route == null || path.isEmpty) return;
    while (ri < path.length - 1 && distanceM(la, lo, path[ri].lat, path[ri].lon) < 20) {
      ri++;
    }
  }

  Future<void> _toggleAwake() async {
    awake = !awake;
    awake ? await WakelockPlus.enable() : await WakelockPlus.disable();
    if (mounted) setState(() {});
  }
  final compass = Compass();
  Position? gps;
  StreamSubscription<Position>? gpsSub;

  @override
  void initState() {
    super.initState();
    target = widget.target;
    compass.start();
    compass.addListener(() {
      if (mounted) setState(() {});
    });
    gpsSub = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 2)).listen((p) {
      if (mounted) {
        setState(() {
          gps = p;
          _advance(p.latitude, p.longitude);
        });
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    if (awake) {
      keepAwakePref().then((keep) => keep ? null : WakelockPlus.disable());
    }
    compass.dispose();
    gpsSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final la = gps?.latitude ?? s.place.lat, lo = gps?.longitude ?? s.place.lon;
    final t = target;
    if (route != null) return _routeView(s, la, lo);
    if (t == null) {
      final list = s.store.places;
      final tracks = s.store.tracks.where((x) => x.points.length > 1).toList();
      return skyScaffold('Ritrova', [
        if (list.isEmpty && tracks.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Salva prima un punto da ritrovare (scheda Punti) o registra un percorso.')),
        if (list.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 6), child: Text('Torna a un punto', style: TextStyle(color: Colors.white60))),
        for (final p in list)
          Card(child: ListTile(leading: const Icon(Icons.place, color: GT.brass), title: Text(p.name), onTap: () => setState(() => target = p))),
        if (tracks.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(4, 12, 4, 6), child: Text('Ripercorri un tragitto a ritroso', style: TextStyle(color: Colors.white60))),
        for (final tr in tracks)
          Card(
            child: ListTile(
              leading: const Icon(Icons.route, color: GT.brass),
              title: Text(tr.name),
              subtitle: Text('${distText(tr.distance)} · ${fullDate(tr.start)}'),
              onTap: () => setState(() => _startRoute(tr, la, lo)),
            ),
          ),
      ]);
    }
    final d = distanceM(la, lo, t.lat, t.lon);
    final b = bearingDeg(la, lo, t.lat, t.lon);
    final heading = compass.heading;
    final rel = heading == null ? b : (b - heading + 360) % 360;
    return skyScaffold('Ritrova: ${t.name}', [
      Center(
        child: SizedBox(
          width: 260,
          height: 260,
          child: Transform.rotate(
            angle: rel * m.pi / 180,
            child: const Icon(Icons.navigation, size: 220, color: GT.brass),
          ),
        ),
      ),
      Center(child: Text(distText(d), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700))),
      Center(
        child: Text(heading == null ? 'Direzione ${deg(b, 0)} ${cardinal(b)} (dal nord): senza bussola, orientarsi con una mappa' : 'Direzione ${deg(b, 0)} ${cardinal(b)}',
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
      ),
      const SizedBox(height: 12),
      infoCard('Dislivello', [kv('Rispetto al punto', ((t.alt - (gps?.altitude ?? s.place.alt))).abs() < 1 ? 'stessa quota' : '${(t.alt - (gps?.altitude ?? s.place.alt)).abs().round()} m ${(t.alt - (gps?.altitude ?? s.place.alt)) > 0 ? 'più in alto' : 'più in basso'}')]),
      SwitchListTile(title: const Text('Tieni lo schermo acceso'), subtitle: const Text('Così la freccia resta sempre visibile'), value: awake, onChanged: (_) => _toggleAwake()),
      TextButton(onPressed: () => setState(() => target = null), child: const Text('Scegli un altro punto')),
    ]);
  }

  Widget _routeView(AppScope s, double la, double lo) {
    final last = path.length - 1;
    final done = ri >= last && distanceM(la, lo, path[last].lat, path[last].lon) < 25;
    var j = ri;
    while (j < last && distanceM(la, lo, path[j].lat, path[j].lon) < 25) {
      j++;
    }
    final wp = path[j];
    final b = bearingDeg(la, lo, wp.lat, wp.lon);
    final heading = compass.heading;
    final rel = heading == null ? b : (b - heading + 360) % 360;
    var off = double.infinity;
    for (final p in path) {
      final d = distanceM(la, lo, p.lat, p.lon);
      if (d < off) off = d;
    }
    final remaining = distanceM(la, lo, path[ri].lat, path[ri].lon) + (pathCum[last] - pathCum[ri]);
    final total = pathCum[last] <= 0 ? 1.0 : pathCum[last];
    return skyScaffold('Ripercorri: ${route!.name}', [
      if (done)
        const Card(child: Padding(padding: EdgeInsets.all(20), child: Center(child: Text('Sei tornato al punto di partenza', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: GT.teal)))))
      else ...[
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: Transform.rotate(angle: rel * m.pi / 180, child: const Icon(Icons.navigation, size: 200, color: GT.brass)),
          ),
        ),
        Center(child: Text('${distText(remaining)} al punto di partenza', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (1 - remaining / total).clamp(0.0, 1.0), minHeight: 8, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 8),
        if (off > 40)
          Card(
            color: GT.signal.withOpacity(0.25),
            child: Padding(padding: const EdgeInsets.all(12), child: Text('Sei fuori dal tragitto di circa ${distText(off)}: segui la freccia per rientrare.')),
          )
        else
          Center(child: Text('Sul tragitto (scarto ${distText(off)})', style: const TextStyle(color: Colors.white60))),
      ],
      SwitchListTile(title: const Text('Tieni lo schermo acceso'), subtitle: const Text('Così la freccia resta sempre visibile'), value: awake, onChanged: (_) => _toggleAwake()),
      Wrap(spacing: 8, children: [
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MapScreen(track: route))),
          icon: const Icon(Icons.map),
          label: const Text('Mappa'),
        ),
        TextButton(onPressed: () => setState(() => route = null), child: const Text('Scegli altro')),
      ]),
    ]);
  }
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.store,
      builder: (context, _) {
        final list = s.store.log;
        return Scaffold(
          appBar: AppBar(title: const Text('Cronologia'), actions: [
            if (list.isNotEmpty)
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'csv') {
                    final b = StringBuffer('data,latitudine,longitudine,quota,pressione,nota\n');
                    for (final e in list) {
                      b.write('${e.date.toIso8601String()},${e.lat},${e.lon},${e.alt.round()},${e.pressure ?? ''},"${e.note}"\n');
                    }
                    await Clipboard.setData(ClipboardData(text: b.toString()));
                    if (context.mounted) _toast(context, 'CSV copiato negli appunti');
                  } else {
                    s.store.log.clear();
                    await s.store.save();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'csv', child: Text('Copia come CSV')),
                  PopupMenuItem(value: 'clear', child: Text('Cancella tutta la cronologia')),
                ],
              ),
          ]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => recordLog(context),
            icon: const Icon(Icons.add),
            label: const Text('Registra'),
          ),
          body: Container(
            decoration: GT.background,
            child: list.isEmpty
                ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Nessuna rilevazione. Tocca «Registra» per aggiungere altezza e posizione a questo elenco.', textAlign: TextAlign.center)))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                    itemCount: list.length,
                    itemBuilder: (c, i) {
                      final e = list[i];
                      return Dismissible(
                        key: ObjectKey(e),
                        direction: DismissDirection.endToStart,
                        background: Container(color: GT.signal, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete)),
                        onDismissed: (_) {
                          s.store.log.remove(e);
                          s.store.save();
                        },
                        child: Card(
                          child: ListTile(
                            title: Text('${e.alt.round()} m', style: const TextStyle(color: GT.brass, fontWeight: FontWeight.w700)),
                            subtitle: Text('${e.lat.toStringAsFixed(5)}, ${e.lon.toStringAsFixed(5)}${e.pressure == null ? '' : ' · ${fnum(e.pressure!, 1)} hPa'}\n${fullDate(e.date)}'),
                            isThreeLine: true,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

// ---- Percorso ----

class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});
  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  bool recording = false;
  final pts = <TrackPoint>[];
  double dist = 0, up = 0, down = 0, maxSpeed = 0;
  DateTime? start;
  Duration elapsed = Duration.zero;
  Timer? timer;
  StreamSubscription<Position>? sub;
  String? error;

  Future<void> _start() async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever || !await Geolocator.isLocationServiceEnabled()) {
        setState(() => error = 'Posizione non disponibile: attivare il GPS e consentire l\'accesso.');
        return;
      }
    } catch (_) {
      setState(() => error = 'Posizione non disponibile su questo dispositivo.');
      return;
    }
    error = null;
    start ??= DateTime.now();
    final base = elapsed;
    final t0 = DateTime.now();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => elapsed = base + DateTime.now().difference(t0)));
    sub = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 5)).listen((p) {
      if (p.accuracy > 50) return;
      setState(() {
        if (pts.isNotEmpty) {
          final l = pts.last;
          dist += distanceM(l.lat, l.lon, p.latitude, p.longitude);
          final dz = p.altitude - l.alt;
          if (dz.abs() >= 3) {
            dz > 0 ? up += dz : down -= dz;
          }
        }
        if (p.speed > maxSpeed) maxSpeed = p.speed;
        pts.add(TrackPoint(p.latitude, p.longitude, p.altitude, DateTime.now().millisecondsSinceEpoch, p.speed < 0 ? 0 : p.speed));
      });
    });
    setState(() => recording = true);
  }

  void _pause() {
    sub?.cancel();
    timer?.cancel();
    setState(() => recording = false);
  }

  Future<void> _finish() async {
    _pause();
    if (pts.length < 2) {
      _reset();
      return;
    }
    final c = TextEditingController(text: 'Percorso del ${start!.day}/${two(start!.month)}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Salva percorso'),
        content: TextField(controller: c, decoration: const InputDecoration(labelText: 'Nome')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Scarta')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Salva')),
        ],
      ),
    );
    if (ok == true && mounted) {
      final s = AppScope.of(context);
      s.store.tracks.insert(0, Track(c.text.trim().isEmpty ? 'Percorso' : c.text.trim(), start!, elapsed.inSeconds.toDouble(), dist, up, down, maxSpeed, List.of(pts)));
      await s.store.save();
    }
    _reset();
  }

  void _reset() => setState(() {
        pts.clear();
        dist = up = down = maxSpeed = 0;
        start = null;
        elapsed = Duration.zero;
      });

  @override
  void dispose() {
    sub?.cancel();
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.store,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Percorso')),
        body: Container(
          decoration: GT.background,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (error != null) Padding(padding: const EdgeInsets.all(8), child: Text(error!, style: const TextStyle(color: GT.signal))),
                if (pts.length > 1) SizedBox(height: 200, child: CustomPaint(size: Size.infinite, painter: _TrackPainter(pts))),
                if (pts.length > 2) Card(child: Padding(padding: const EdgeInsets.all(12), child: ProfileChart(TrackStats.of(Track('', start ?? DateTime.now(), 0, dist, up, down, maxSpeed, pts))))),
                infoCard(recording ? 'In registrazione' : (pts.isEmpty ? 'Nuovo percorso' : 'In pausa'), [
                  kv('Tempo', '${two(elapsed.inHours)}:${two(elapsed.inMinutes % 60)}:${two(elapsed.inSeconds % 60)}'),
                  kv('Distanza', distText(dist)),
                  kv('Salita / discesa', '${up.round()} m / ${down.round()} m'),
                  if (pts.isNotEmpty) kv('Quota attuale', '${pts.last.alt.round()} m'),
                  kv('Velocità massima', '${fnum(maxSpeed * 3.6, 1)} km/h'),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: recording ? _pause : _start,
                      icon: Icon(recording ? Icons.pause : Icons.play_arrow),
                      label: Text(recording ? 'Pausa' : (pts.isEmpty ? 'Avvia' : 'Riprendi')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (pts.isNotEmpty) OutlinedButton.icon(onPressed: _finish, icon: const Icon(Icons.stop), label: const Text('Termina')),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  const Expanded(child: Text('Percorsi salvati', style: TextStyle(color: Colors.white60))),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MapScreen())),
                    icon: const Icon(Icons.map, size: 16),
                    label: const Text('Mappa'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      try {
                        final list = await pickGpx();
                        if (list.isEmpty) {
                          if (context.mounted) _toast(context, 'Nessun percorso trovato nel file');
                          return;
                        }
                        s.store.tracks.insertAll(0, list);
                        await s.store.save();
                        if (context.mounted) _toast(context, list.length == 1 ? 'Percorso importato' : '${list.length} percorsi importati');
                      } catch (_) {
                        if (context.mounted) _toast(context, 'Impossibile leggere il file');
                      }
                    },
                    icon: const Icon(Icons.file_open, size: 16),
                    label: const Text('Importa GPX'),
                  ),
                ]),
                for (final t in s.store.tracks)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.route, color: GT.brass),
                      title: Text(t.name),
                      subtitle: Text('${distText(t.distance)} · ${fullDate(t.start)}'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackDetail(t))),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  final List<TrackPoint> pts;
  _TrackPainter(this.pts);
  @override
  void paint(Canvas canvas, Size size) {
    var minLa = 90.0, maxLa = -90.0, minLo = 180.0, maxLo = -180.0;
    for (final p in pts) {
      minLa = m.min(minLa, p.lat);
      maxLa = m.max(maxLa, p.lat);
      minLo = m.min(minLo, p.lon);
      maxLo = m.max(maxLo, p.lon);
    }
    final k = m.cos((minLa + maxLa) / 2 * m.pi / 180);
    final w = (maxLo - minLo) * k, h = maxLa - minLa;
    final sc = m.min((size.width - 20) / (w == 0 ? 1e-9 : w), (size.height - 20) / (h == 0 ? 1e-9 : h));
    final ox = (size.width - w * sc) / 2, oy = (size.height - h * sc) / 2;
    Offset pt(TrackPoint p) => Offset(ox + (p.lon - minLo) * k * sc, size.height - oy - (p.lat - minLa) * sc);
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = pt(pts[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = GT.brass..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(pt(pts.first), 6, Paint()..color = GT.teal);
    canvas.drawCircle(pt(pts.last), 6, Paint()..color = GT.signal);
  }

  @override
  bool shouldRepaint(_TrackPainter o) => true;
}

class TrackDetail extends StatelessWidget {
  final Track t;
  const TrackDetail(this.t, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final st = TrackStats.of(t);
    final d = Duration(seconds: t.duration.round());
    final avg = st.moving.inSeconds > 0 ? t.distance / st.moving.inSeconds * 3.6 : 0.0;
    return skyScaffold(t.name, [
      if (t.points.length > 1) SizedBox(height: 220, child: CustomPaint(size: Size.infinite, painter: _TrackPainter(t.points))),
      const SizedBox(height: 8),
      if (t.points.length > 1) Card(child: Padding(padding: const EdgeInsets.all(12), child: ProfileChart(st))),
      infoCard(fullDate(t.start), [
        kv('Distanza', distText(t.distance)),
        kv('Durata totale', clock(d)),
        kv('In movimento', clock(st.moving)),
        kv('Velocità media (in movimento)', st.moving.inSeconds == 0 ? '–' : '${fnum(avg, 1)} km/h'),
        kv('Velocità massima', '${fnum(t.maxSpeed * 3.6, 1)} km/h'),
        kv('Salita / discesa', '${t.ascent.round()} m / ${t.descent.round()} m'),
        kv('Quota minima / massima', '${st.minAlt.round()} m / ${st.maxAlt.round()} m'),
        kv('Pendenza massima', 'salita ${st.maxGrade.round()}% · discesa ${st.maxDescentGrade.abs().round()}%'),
        kv('Tempo stimato (Naismith)', clock(st.naismith)),
        kv('Punti registrati', '${t.points.length}'),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MapScreen(track: t))),
          icon: const Icon(Icons.map),
          label: const Text('Mappa'),
        ),
        FilledButton.tonalIcon(
          onPressed: () async {
            try {
              _toast(context, await exportGpx(t));
            } catch (_) {
              Clipboard.setData(ClipboardData(text: t.gpx()));
              if (context.mounted) _toast(context, 'Condivisione non riuscita: GPX copiato negli appunti');
            }
          },
          icon: const Icon(Icons.ios_share),
          label: const Text('Esporta GPX'),
        ),
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: t.gpx()));
            _toast(context, 'GPX copiato negli appunti');
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copia'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            s.store.tracks.remove(t);
            await s.store.save();
            if (context.mounted) Navigator.pop(context);
          },
          icon: const Icon(Icons.delete),
          label: const Text('Elimina'),
        ),
      ]),
    ]);
  }
}
