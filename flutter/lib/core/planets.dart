import 'dart:math' as m;
import 'astro.dart';

enum Planet { mercury, venus, earth, mars, jupiter, saturn, uranus, neptune, pluto }

extension PlanetInfo on Planet {
  String get italian => const {
        Planet.mercury: 'Mercurio', Planet.venus: 'Venere', Planet.earth: 'Terra', Planet.mars: 'Marte',
        Planet.jupiter: 'Giove', Planet.saturn: 'Saturno', Planet.uranus: 'Urano', Planet.neptune: 'Nettuno',
        Planet.pluto: 'Plutone',
      }[this]!;
  String get glyph => const {
        Planet.mercury: '☿', Planet.venus: '♀', Planet.earth: '⊕', Planet.mars: '♂', Planet.jupiter: '♃',
        Planet.saturn: '♄', Planet.uranus: '♅', Planet.neptune: '♆', Planet.pluto: '♇',
      }[this]!;
  double get diameterKm => const {
        Planet.mercury: 4879.0, Planet.venus: 12104.0, Planet.earth: 12756.0, Planet.mars: 6792.0,
        Planet.jupiter: 142984.0, Planet.saturn: 120536.0, Planet.uranus: 51118.0, Planet.neptune: 49528.0,
        Planet.pluto: 2377.0,
      }[this]!;
  static List<Planet> get observable => Planet.values.where((p) => p != Planet.earth).toList();
}

class PlanetPosition {
  final double ra, dec, eclipticLongitude, eclipticLatitude, distanceAU, sunDistanceAU;
  final double elongation, phaseAngle, illumination, magnitude, angularDiameter, heliocentricLongitude;
  const PlanetPosition(this.ra, this.dec, this.eclipticLongitude, this.eclipticLatitude, this.distanceAU,
      this.sunDistanceAU, this.elongation, this.phaseAngle, this.illumination, this.magnitude,
      this.angularDiameter, this.heliocentricLongitude);
}

// Elementi kepleriani approssimati (E. M. Standish, JPL, 1800–2050):
// [a, da, e, de, i, di, L, dL, w, dw, O, dO]
const Map<String, List<double>> _elements = {
  'mercury': [0.38709927, 0.00000037, 0.20563593, 0.00001906, 7.00497902, -0.00594749, 252.25032350, 149472.67411175, 77.45779628, 0.16047689, 48.33076593, -0.12534081],
  'venus': [0.72333566, 0.00000390, 0.00677672, -0.00004107, 3.39467605, -0.00078890, 181.97909950, 58517.81538729, 131.60246718, 0.00268329, 76.67984255, -0.27769418],
  'earth': [1.00000261, 0.00000562, 0.01671123, -0.00004392, -0.00001531, -0.01294668, 100.46457166, 35999.37244981, 102.93768193, 0.32327364, 0.0, 0.0],
  'mars': [1.52371034, 0.00001847, 0.09339410, 0.00007882, 1.84969142, -0.00813131, -4.55343205, 19140.30268499, -23.94362959, 0.44441088, 49.55953891, -0.29257343],
  'jupiter': [5.20288700, -0.00011607, 0.04838624, -0.00013253, 1.30439695, -0.00183714, 34.39644051, 3034.74612775, 14.72847983, 0.21252668, 100.47390909, 0.20469106],
  'saturn': [9.53667594, -0.00125060, 0.05386179, -0.00050991, 2.48599187, 0.00193609, 49.95424423, 1222.49362201, 92.59887831, -0.41897216, 113.66242448, -0.28867794],
  'uranus': [19.18916464, -0.00196176, 0.04725744, -0.00004397, 0.77263783, -0.00242939, 313.23810451, 428.48202785, 170.95427630, 0.40805281, 74.01692503, 0.04240589],
  'neptune': [30.06992276, 0.00026291, 0.00859048, 0.00005105, 1.77004347, 0.00035372, -55.12002969, 218.45945325, 44.96476227, -0.32241464, 131.78422574, -0.00508664],
  'pluto': [39.48211675, -0.00031596, 0.24882730, 0.00005170, 17.14001206, 0.00004818, 238.92903833, 145.20780515, 224.06891629, -0.04062942, 110.30393684, -0.01183482],
};

({double x, double y, double z}) heliocentric(Planet p, double jd) {
  final t = (jd - 2451545.0) / 36525;
  final el = _elements[p.name]!;
  final a = el[0] + el[1] * t;
  final e = el[2] + el[3] * t;
  final inc = (el[4] + el[5] * t) * rad;
  final l = el[6] + el[7] * t;
  final w = el[8] + el[9] * t;
  final o = (el[10] + el[11] * t) * rad;
  var mm = (l - w) % 360;
  if (mm > 180) mm -= 360;
  if (mm < -180) mm += 360;
  final mr = mm * rad;
  var big = mr + e * m.sin(mr);
  for (var k = 0; k < 12; k++) {
    final d = (big - e * m.sin(big) - mr) / (1 - e * m.cos(big));
    big -= d;
    if (d.abs() < 1e-10) break;
  }
  final xp = a * (m.cos(big) - e);
  final yp = a * m.sqrt(1 - e * e) * m.sin(big);
  final om = (w * rad) - o;
  final cw = m.cos(om), sw = m.sin(om), co = m.cos(o), so = m.sin(o), ci = m.cos(inc), si = m.sin(inc);
  final x = (cw * co - sw * so * ci) * xp + (-sw * co - cw * so * ci) * yp;
  final y = (cw * so + sw * co * ci) * xp + (-sw * so + cw * co * ci) * yp;
  final z = (sw * si) * xp + (cw * si) * yp;
  return (x: x, y: y, z: z);
}

double precession(double jd) {
  final t = (jd - 2451545.0) / 36525;
  return 1.396971 * t + 0.0003086 * t * t;
}

PlanetPosition planetPosition(Planet p, double jd) {
  final h = heliocentric(p, jd);
  final e = heliocentric(Planet.earth, jd);
  final gx = h.x - e.x, gy = h.y - e.y, gz = h.z - e.z;
  final delta = m.sqrt(gx * gx + gy * gy + gz * gz);
  final r = m.sqrt(h.x * h.x + h.y * h.y + h.z * h.z);
  final bigR = m.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);

  final lon2000 = norm360(m.atan2(gy, gx) / rad);
  final lat = m.atan2(gz, m.sqrt(gx * gx + gy * gy)) / rad;
  final lonDate = norm360(lon2000 + precession(jd));

  const eps = 23.43928 * rad;
  final xe = gx;
  final ye = gy * m.cos(eps) - gz * m.sin(eps);
  final ze = gy * m.sin(eps) + gz * m.cos(eps);
  final ra2000 = norm360(m.atan2(ye, xe) / rad);
  final dec2000 = m.asin((ze / delta).clamp(-1.0, 1.0)) / rad;
  final now = starPosition(ra2000, dec2000, jd);

  final sunLon = norm360(m.atan2(-e.y, -e.x) / rad);
  final cosEl = ((bigR * bigR + delta * delta - r * r) / (2 * bigR * delta)).clamp(-1.0, 1.0);
  final elongationMag = m.acos(cosEl) / rad;
  final sign = wrap180(lon2000 - sunLon) >= 0 ? 1.0 : -1.0;
  final cosI = ((r * r + delta * delta - bigR * bigR) / (2 * r * delta)).clamp(-1.0, 1.0);
  final phase = m.acos(cosI) / rad;
  final illum = (1 + cosI) / 2;
  final mag = _magnitude(p, r, delta, phase);
  final km = delta * 149597870.7;
  final angular = 2 * m.atan((p.diameterKm / 2) / km) / rad * 3600;

  return PlanetPosition(now.ra, now.dec, lonDate, lat, delta, r, elongationMag * sign, phase, illum, mag,
      angular, norm360(m.atan2(h.y, h.x) / rad));
}

double _magnitude(Planet p, double r, double delta, double i) {
  final d = 5 * (m.log(r * delta) / m.ln10);
  switch (p) {
    case Planet.mercury:
      return -0.42 + d + 0.0380 * i - 0.000273 * i * i + 0.000002 * i * i * i;
    case Planet.venus:
      return -4.40 + d + 0.0009 * i + 0.000239 * i * i - 0.00000065 * i * i * i;
    case Planet.earth:
      return 0;
    case Planet.mars:
      return -1.52 + d + 0.016 * i;
    case Planet.jupiter:
      return -9.40 + d + 0.005 * i;
    case Planet.saturn:
      return -8.88 + d;
    case Planet.uranus:
      return -7.19 + d;
    case Planet.neptune:
      return -6.87 + d;
    case Planet.pluto:
      return -1.0 + d;
  }
}

Equ planetEq(Planet p, double jd) {
  final q = planetPosition(p, jd);
  return Equ(q.ra, q.dec);
}
