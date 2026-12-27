import 'dart:math' as m;
import 'astro.dart';

const double synodicMonth = 29.530588;

class MoonState {
  final double elongation, illumination, ageDays, distanceKm, angularDiameter;
  const MoonState(this.elongation, this.illumination, this.ageDays, this.distanceKm, this.angularDiameter);
  bool get waxing => elongation < 180;
  String get name {
    final e = elongation;
    if (e < 22.5 || e >= 337.5) return 'Luna nuova';
    if (e < 67.5) return 'Luna crescente';
    if (e < 112.5) return 'Primo quarto';
    if (e < 157.5) return 'Gibbosa crescente';
    if (e < 202.5) return 'Luna piena';
    if (e < 247.5) return 'Gibbosa calante';
    if (e < 292.5) return 'Ultimo quarto';
    return 'Luna calante';
  }
}

class PhaseEvent {
  final String name;
  final DateTime date;
  const PhaseEvent(this.name, this.date);
}

double _eclLon(double ra, double dec) {
  const eps = 23.439 * rad;
  final a = ra * rad, d = dec * rad;
  return norm360(m.atan2(m.sin(a) * m.cos(eps) + m.tan(d) * m.sin(eps), m.cos(a)) / rad);
}

double moonElongation(DateTime date) {
  final jd = julianDate(date);
  final mo = moonEq(jd);
  final s = sunEq(jd);
  return norm360(_eclLon(mo.ra, mo.dec) - _eclLon(s.ra, s.dec));
}

MoonState moonState(DateTime date) {
  final jd = julianDate(date);
  final mo = moonEq(jd);
  final e = moonElongation(date);
  final illum = (1 - m.cos(e * rad)) / 2;
  final distance = 6378.14 / m.sin(mo.parallax * rad);
  final diameter = 2 * m.atan(1737.4 / distance) / rad * 60;
  return MoonState(e, illum, e / 360 * synodicMonth, distance, diameter);
}

List<PhaseEvent> upcomingPhases(DateTime start, {int count = 8}) {
  const names = ['Luna nuova', 'Primo quarto', 'Luna piena', 'Ultimo quarto'];
  final out = <PhaseEvent>[];
  var t = start;
  var prev = (moonElongation(t) / 90).floor() % 4;
  final limit = start.add(const Duration(days: 130));
  while (out.length < count && t.isBefore(limit)) {
    final n = t.add(const Duration(hours: 1));
    final q = (moonElongation(n) / 90).floor() % 4;
    if (q != prev) {
      final target = q * 90.0;
      var lo = t.millisecondsSinceEpoch, hi = n.millisecondsSinceEpoch;
      for (var k = 0; k < 24; k++) {
        final mid = (lo + hi) ~/ 2;
        if (wrap180(moonElongation(DateTime.fromMillisecondsSinceEpoch(mid)) - target) < 0) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      out.add(PhaseEvent(names[q], DateTime.fromMillisecondsSinceEpoch(hi)));
      prev = q;
    }
    t = n;
  }
  return out;
}
