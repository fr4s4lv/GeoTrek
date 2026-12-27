import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SavedPlace {
  String name, note;
  double lat, lon, alt;
  DateTime date;
  SavedPlace(this.name, this.note, this.lat, this.lon, this.alt, this.date);
  Map<String, dynamic> toJson() => {'name': name, 'note': note, 'lat': lat, 'lon': lon, 'alt': alt, 'date': date.toIso8601String()};
  factory SavedPlace.fromJson(Map<String, dynamic> j) => SavedPlace(j['name'], j['note'] ?? '', (j['lat'] as num).toDouble(),
      (j['lon'] as num).toDouble(), (j['alt'] as num?)?.toDouble() ?? 0, DateTime.parse(j['date']));
}

class LogEntry {
  double lat, lon, alt;
  double? pressure;
  String note;
  DateTime date;
  LogEntry(this.lat, this.lon, this.alt, this.pressure, this.note, this.date);
  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon, 'alt': alt, 'p': pressure, 'note': note, 'date': date.toIso8601String()};
  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble(),
      (j['alt'] as num?)?.toDouble() ?? 0, (j['p'] as num?)?.toDouble(), j['note'] ?? '', DateTime.parse(j['date']));
}

class TrackPoint {
  final double lat, lon, alt;
  final int t; // millisecondi dal 1970
  final double speed;
  const TrackPoint(this.lat, this.lon, this.alt, this.t, this.speed);
  List<num> toJson() => [lat, lon, alt, t, speed];
  factory TrackPoint.fromJson(List j) =>
      TrackPoint((j[0] as num).toDouble(), (j[1] as num).toDouble(), (j[2] as num).toDouble(), (j[3] as num).toInt(), (j[4] as num).toDouble());
}

class Track {
  String name;
  DateTime start;
  double duration, distance, ascent, descent, maxSpeed;
  List<TrackPoint> points;
  Track(this.name, this.start, this.duration, this.distance, this.ascent, this.descent, this.maxSpeed, this.points);
  Map<String, dynamic> toJson() => {
        'name': name, 'start': start.toIso8601String(), 'duration': duration, 'distance': distance,
        'ascent': ascent, 'descent': descent, 'maxSpeed': maxSpeed, 'pts': [for (final p in points) p.toJson()],
      };
  factory Track.fromJson(Map<String, dynamic> j) => Track(
        j['name'], DateTime.parse(j['start']), (j['duration'] as num).toDouble(), (j['distance'] as num).toDouble(),
        (j['ascent'] as num).toDouble(), (j['descent'] as num).toDouble(), (j['maxSpeed'] as num).toDouble(),
        [for (final p in j['pts'] as List) TrackPoint.fromJson(p as List)],
      );

  String gpx() {
    final b = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n<gpx version="1.1" creator="GeoTrek" xmlns="http://www.topografix.com/GPX/1/1">\n');
    b.write('<trk><name>${name.replaceAll('&', 'e').replaceAll('<', '')}</name><trkseg>\n');
    for (final p in points) {
      b.write('<trkpt lat="${p.lat.toStringAsFixed(6)}" lon="${p.lon.toStringAsFixed(6)}"><ele>${p.alt.toStringAsFixed(1)}</ele>'
          '<time>${DateTime.fromMillisecondsSinceEpoch(p.t, isUtc: true).toIso8601String()}</time></trkpt>\n');
    }
    b.write('</trkseg></trk></gpx>\n');
    return b.toString();
  }
}

/// Dati dell'utente (punti, cronologia, percorsi) salvati sul dispositivo.
class Store extends ChangeNotifier {
  final places = <SavedPlace>[];
  final log = <LogEntry>[];
  final tracks = <Track>[];

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    List<T> read<T>(String k, T Function(Map<String, dynamic>) f) {
      try {
        final s = p.getString(k);
        if (s == null) return [];
        return [for (final e in jsonDecode(s) as List) f(e as Map<String, dynamic>)];
      } catch (_) {
        return [];
      }
    }

    places..clear()..addAll(read('places', SavedPlace.fromJson));
    log..clear()..addAll(read('log', LogEntry.fromJson));
    tracks..clear()..addAll(read('tracks', Track.fromJson));
    notifyListeners();
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('places', jsonEncode([for (final x in places) x.toJson()]));
    await p.setString('log', jsonEncode([for (final x in log) x.toJson()]));
    await p.setString('tracks', jsonEncode([for (final x in tracks) x.toJson()]));
    notifyListeners();
  }
}
