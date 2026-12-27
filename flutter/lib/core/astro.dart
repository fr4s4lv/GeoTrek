import 'dart:math' as m;

const double rad = m.pi / 180;

double norm360(double d) {
  final v = d % 360;
  return v < 0 ? v + 360 : v;
}

double wrap180(double d) {
  var v = norm360(d);
  if (v > 180) v -= 360;
  return v;
}

double julianDate(DateTime d) => d.toUtc().millisecondsSinceEpoch / 86400000.0 + 2440587.5;

/// Tempo siderale medio di Greenwich, in gradi.
double gmst(double jd) {
  final d = jd - 2451545.0;
  final t = d / 36525;
  return norm360(280.46061837 + 360.98564736629 * d + 0.000387933 * t * t - t * t * t / 38710000);
}

class Equ {
  final double ra, dec, parallax;
  const Equ(this.ra, this.dec, [this.parallax = 0]);
}

class Horiz {
  final double alt, az, ha;
  const Horiz(this.alt, this.az, this.ha);
}

Equ sunEq(double jd) {
  final n = jd - 2451545.0;
  final l = norm360(280.460 + 0.9856474 * n);
  final g = norm360(357.528 + 0.9856003 * n) * rad;
  final lambda = (l + 1.915 * m.sin(g) + 0.020 * m.sin(2 * g)) * rad;
  final eps = (23.439 - 0.0000004 * n) * rad;
  final ra = m.atan2(m.cos(eps) * m.sin(lambda), m.cos(lambda)) / rad;
  final dec = m.asin(m.sin(eps) * m.sin(lambda)) / rad;
  return Equ(norm360(ra), dec, 0.0024);
}

Equ moonEq(double jd) {
  final t = (jd - 2451545.0) / 36525;
  double s(double a, double b) => m.sin((a + b * t) * rad);
  double c(double a, double b) => m.cos((a + b * t) * rad);

  var lamDeg = 218.32 + 481267.881 * t;
  lamDeg += 6.29 * s(135.0, 477198.87);
  lamDeg -= 1.27 * s(259.3, -413335.36);
  lamDeg += 0.66 * s(235.7, 890534.22);
  lamDeg += 0.21 * s(269.9, 954397.70);
  lamDeg -= 0.19 * s(357.5, 35999.05);
  lamDeg -= 0.11 * s(186.5, 966404.05);

  var betaDeg = 5.13 * s(93.3, 483202.02);
  betaDeg += 0.28 * s(228.2, 960400.89);
  betaDeg -= 0.28 * s(318.3, 6003.15);
  betaDeg -= 0.17 * s(217.6, -407332.21);

  var par = 0.9508;
  par += 0.0518 * c(135.0, 477198.87);
  par += 0.0095 * c(259.3, -413335.36);
  par += 0.0078 * c(235.7, 890534.22);
  par += 0.0028 * c(269.9, 954397.70);

  final lam = lamDeg * rad;
  final beta = betaDeg * rad;
  final eps = (23.439 - 0.0130 * t) * rad;
  final x = m.cos(beta) * m.cos(lam);
  final y = m.cos(eps) * m.cos(beta) * m.sin(lam) - m.sin(eps) * m.sin(beta);
  final z = m.sin(eps) * m.cos(beta) * m.sin(lam) + m.cos(eps) * m.sin(beta);
  return Equ(norm360(m.atan2(y, x) / rad), m.asin(z.clamp(-1.0, 1.0)) / rad, par);
}

/// Coordinate di una stella alla data (precessione approssimata).
Equ starPosition(double ra, double dec, double jd) {
  final years = (jd - 2451545.0) / 365.25;
  final a = ra * rad;
  final d = dec * rad;
  final dRa = (46.1 + 20.04 * m.sin(a) * m.tan(d)) / 3600 * years;
  final dDec = 20.04 * m.cos(a) / 3600 * years;
  return Equ(norm360(ra + dRa), dec + dDec);
}

Horiz horizontal(double ra, double dec, double jd, double lat, double lon) {
  final lst = gmst(jd) + lon;
  final h = (lst - ra) * rad;
  final p = lat * rad;
  final d = dec * rad;
  final sinAlt = m.sin(p) * m.sin(d) + m.cos(p) * m.cos(d) * m.cos(h);
  final alt = m.asin(sinAlt.clamp(-1.0, 1.0));
  final az = m.atan2(m.sin(h), m.cos(h) * m.sin(p) - m.tan(d) * m.cos(p)) / rad + 180;
  return Horiz(alt / rad, norm360(az), wrap180(lst - ra));
}

/// Rifrazione da altezza vera ad apparente (Bennett), in gradi.
double refractionToApparent(double trueAlt) {
  if (trueAlt <= -1) return 0;
  return 1 / m.tan((trueAlt + 7.31 / (trueAlt + 4.4)) * rad) / 60;
}

class RiseSet {
  final DateTime? rise, set, transit;
  final double maxAltitude;
  const RiseSet(this.rise, this.set, this.transit, this.maxAltitude);
}

/// Alba, tramonto e culminazione di un corpo nel giorno locale di [date].
RiseSet riseSet(Equ Function(double jd) pos, DateTime date, double lat, double lon, double threshold) {
  final start = DateTime(date.year, date.month, date.day);
  DateTime? rise, set, transit;
  var maxAlt = -90.0;
  double? prev;
  for (var minute = 0; minute <= 1440; minute++) {
    final t = start.add(Duration(minutes: minute));
    final jd = julianDate(t);
    final e = pos(jd);
    final alt = horizontal(e.ra, e.dec, jd, lat, lon).alt;
    if (alt > maxAlt) {
      maxAlt = alt;
      transit = t;
    }
    if (prev != null) {
      if (prev < threshold && alt >= threshold && rise == null) rise = t;
      if (prev >= threshold && alt < threshold && set == null) set = t;
    }
    prev = alt;
  }
  if (maxAlt < threshold) transit = null;
  return RiseSet(rise, set, transit, maxAlt);
}

const double sunThreshold = -0.833;
const double moonThreshold = 0.125;
