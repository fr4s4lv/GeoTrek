import 'dart:math' as m;
import 'geo.dart';
import 'store.dart';

/// Numeri di un percorso: distanza progressiva, quota levigata, dislivelli, pendenze e tempi.
class TrackStats {
  final List<double> cum; // metri dall'inizio, per ogni punto
  final List<double> ele; // quota levigata
  final double distance, ascent, descent, minAlt, maxAlt, maxGrade, maxDescentGrade;
  final Duration total, moving;
  final Duration naismith;
  TrackStats._(this.cum, this.ele, this.distance, this.ascent, this.descent, this.minAlt, this.maxAlt, this.maxGrade, this.maxDescentGrade, this.total, this.moving,
      this.naismith);

  /// Regola di Naismith: 5 km/h in piano più un'ora ogni 600 m di salita.
  static Duration naismithFor(double meters, double ascent) => Duration(seconds: ((meters / 5000 + ascent / 600) * 3600).round());

  factory TrackStats.of(Track t) {
    final p = t.points;
    final n = p.length;
    final cum = List<double>.filled(n, 0);
    for (var i = 1; i < n; i++) {
      cum[i] = cum[i - 1] + distanceM(p[i - 1].lat, p[i - 1].lon, p[i].lat, p[i].lon);
    }
    final ele = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      var s = 0.0, c = 0;
      for (var j = m.max(0, i - 2); j <= m.min(n - 1, i + 2); j++) {
        s += p[j].alt;
        c++;
      }
      ele[i] = c == 0 ? 0 : s / c;
    }
    var up = 0.0, down = 0.0, ref = n > 0 ? ele[0] : 0.0;
    for (var i = 1; i < n; i++) {
      final d = ele[i] - ref;
      if (d >= 3) {
        up += d;
        ref = ele[i];
      } else if (d <= -3) {
        down -= d;
        ref = ele[i];
      }
    }
    var lo = double.infinity, hi = -double.infinity;
    for (final e in ele) {
      lo = m.min(lo, e);
      hi = m.max(hi, e);
    }
    if (n == 0) {
      lo = 0;
      hi = 0;
    }
    // pendenza massima su tratti di almeno 50 m
    var gUp = 0.0, gDown = 0.0, j = 0;
    for (var i = 0; i < n; i++) {
      while (j < i && cum[i] - cum[j + 1] >= 50) {
        j++;
      }
      final d = cum[i] - cum[j];
      if (d >= 50) {
        final g = (ele[i] - ele[j]) / d * 100;
        gUp = m.max(gUp, g);
        gDown = m.min(gDown, g);
      }
    }
    var moving = 0.0;
    for (var i = 1; i < n; i++) {
      final dt = (p[i].t - p[i - 1].t) / 1000;
      final d = cum[i] - cum[i - 1];
      if (dt > 0 && dt < 300 && d / dt > 0.3) moving += dt;
    }
    final total = n > 1 ? Duration(milliseconds: p.last.t - p.first.t) : Duration.zero;
    final dist = n > 0 ? cum.last : 0.0;
    return TrackStats._(cum, ele, dist, up, down, lo, hi, gUp, gDown, total, Duration(seconds: moving.round()), naismithFor(dist, up));
  }
}

String clock(Duration d) => '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Legge un file GPX (tracce, percorsi e punti) e restituisce il percorso, o null se non ci sono punti.
Track? parseGpx(String xml, {String fallbackName = 'Percorso importato'}) {
  final pts = <TrackPoint>[];
  final tag = RegExp(r'<(trkpt|rtept)\b([^>]*?)(/>|>(.*?)</\1>)', dotAll: true);
  double? attr(String a, String k) {
    final r = RegExp('$k\\s*=\\s*["\']([^"\']+)["\']').firstMatch(a);
    return r == null ? null : double.tryParse(r.group(1)!);
  }

  var fakeT = DateTime.now().millisecondsSinceEpoch;
  for (final mt in tag.allMatches(xml)) {
    final la = attr(mt.group(2)!, 'lat'), lo = attr(mt.group(2)!, 'lon');
    if (la == null || lo == null) continue;
    final body = mt.group(4) ?? '';
    final ele = double.tryParse(RegExp(r'<ele>\s*([^<\s]+)\s*</ele>').firstMatch(body)?.group(1) ?? '') ?? 0;
    final ts = RegExp(r'<time>\s*([^<\s]+)\s*</time>').firstMatch(body)?.group(1);
    final dt = ts == null ? null : DateTime.tryParse(ts);
    final t = dt?.millisecondsSinceEpoch ?? (fakeT += 1000);
    pts.add(TrackPoint(la, lo, ele, t, 0));
  }
  if (pts.length < 2) return null;
  var dist = 0.0, maxV = 0.0;
  final withSpeed = <TrackPoint>[pts.first];
  for (var i = 1; i < pts.length; i++) {
    final d = distanceM(pts[i - 1].lat, pts[i - 1].lon, pts[i].lat, pts[i].lon);
    dist += d;
    final dt = (pts[i].t - pts[i - 1].t) / 1000;
    final v = dt > 0 ? d / dt : 0.0;
    if (v < 60) maxV = m.max(maxV, v);
    withSpeed.add(TrackPoint(pts[i].lat, pts[i].lon, pts[i].alt, pts[i].t, v < 60 ? v : 0));
  }
  final name = RegExp(r'<name>\s*([^<]+?)\s*</name>').firstMatch(xml)?.group(1) ?? fallbackName;
  final tr = Track(name.replaceAll('&amp;', '&'), DateTime.fromMillisecondsSinceEpoch(pts.first.t), (pts.last.t - pts.first.t) / 1000, dist, 0, 0, maxV, withSpeed);
  final st = TrackStats.of(tr);
  tr.ascent = st.ascent;
  tr.descent = st.descent;
  return tr;
}
