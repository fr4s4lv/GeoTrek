import 'dart:convert';
import 'dart:math' as m;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'astro.dart';

// Passaggi della ISS. Elementi orbitali (TLE) da CelesTrak; propagazione con J2 e decadimento
// (non è un SGP4 completo: basta per i passaggi dei prossimi giorni).

String _sub(String s, int a, int b) => a >= s.length ? '' : s.substring(a, m.min(b, s.length));

class Tle {
  final String name, line1, line2;
  final DateTime fetched;
  const Tle(this.name, this.line1, this.line2, this.fetched);

  double get inclination => double.tryParse(_sub(line2, 8, 16).trim()) ?? 51.6;
  double get raan => double.tryParse(_sub(line2, 17, 25).trim()) ?? 0;
  double get eccentricity => double.tryParse('0.${_sub(line2, 26, 33).trim()}') ?? 0;
  double get argPerigee => double.tryParse(_sub(line2, 34, 42).trim()) ?? 0;
  double get meanAnomaly => double.tryParse(_sub(line2, 43, 51).trim()) ?? 0;
  double get meanMotion => double.tryParse(_sub(line2, 52, 63).trim()) ?? 15.5;
  double get ndot2 => double.tryParse(_sub(line1, 33, 43).trim()) ?? 0;

  DateTime? get epoch {
    final yy = int.tryParse(_sub(line1, 18, 20));
    final day = double.tryParse(_sub(line1, 20, 32));
    if (yy == null || day == null) return null;
    final year = yy < 57 ? 2000 + yy : 1900 + yy;
    return DateTime.utc(year, 1, 1).add(Duration(milliseconds: ((day - 1) * 86400000).round()));
  }

  static Tle? parse(String text) {
    final lines = text.split(RegExp(r'[\r\n]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final i1 = lines.indexWhere((l) => l.startsWith('1 ') && l.length >= 60);
    if (i1 < 0 || i1 + 1 >= lines.length || !lines[i1 + 1].startsWith('2 ') || lines[i1 + 1].length < 60) return null;
    return Tle(i1 > 0 ? lines[i1 - 1] : 'ISS (ZARYA)', lines[i1], lines[i1 + 1], DateTime.now());
  }

  Map<String, dynamic> toJson() => {'n': name, 'l1': line1, 'l2': line2, 'f': fetched.toIso8601String()};
  factory Tle.fromJson(Map<String, dynamic> j) => Tle(j['n'], j['l1'], j['l2'], DateTime.parse(j['f']));
}

class SatPass {
  final DateTime rise, peak, set;
  final double maxElevation, riseAz, peakAz, setAz;
  final bool visible;
  const SatPass(this.rise, this.peak, this.set, this.maxElevation, this.riseAz, this.peakAz, this.setAz, this.visible);
}

class _Model {
  static const re = 6378.137;
  static const j2 = 1.08262668e-3;
  final double epochJD, a, e, i, raan0, w0, m0, raanRate, wRate, mRate, ndot2;
  _Model._(this.epochJD, this.a, this.e, this.i, this.raan0, this.w0, this.m0, this.raanRate, this.wRate, this.mRate, this.ndot2);

  static _Model? from(Tle t) {
    final ep = t.epoch;
    if (ep == null) return null;
    final e = t.eccentricity;
    final i = t.inclination * rad;
    const ke = 0.0743669161;
    const k2 = 0.5 * 1.082616e-3;
    final n0 = t.meanMotion * 2 * m.pi / 1440;
    final ci = m.cos(i);
    final a1 = m.pow(ke / n0, 2.0 / 3.0).toDouble();
    final d1 = 1.5 * k2 * (3 * ci * ci - 1) / (a1 * a1 * m.pow(1 - e * e, 1.5));
    final a0 = a1 * (1 - d1 / 3 - d1 * d1 - 134.0 / 81.0 * d1 * d1 * d1);
    final d0 = 1.5 * k2 * (3 * ci * ci - 1) / (a0 * a0 * m.pow(1 - e * e, 1.5));
    final nn = n0 / (1 + d0);
    final aa = a0 / (1 - d0);
    final a = aa * re;
    final p = a * (1 - e * e);
    final f = m.pow(re / p, 2).toDouble();
    return _Model._(
      julianDate(ep), a, e, i, t.raan * rad, t.argPerigee * rad, t.meanAnomaly * rad,
      -1.5 * j2 * f * nn * ci,
      0.75 * j2 * f * nn * (5 * ci * ci - 1),
      nn * (1 + 0.75 * j2 * f * nn.sign * m.sqrt(1 - e * e) * (3 * ci * ci - 1)),
      t.ndot2,
    );
  }

  List<double> eci(double jd) {
    final tmin = (jd - epochJD) * 1440;
    final om = raan0 + raanRate * tmin;
    final w = w0 + wRate * tmin;
    final mm = m0 + mRate * tmin + 2 * m.pi * ndot2 * m.pow(tmin / 1440, 2);
    var ea = mm;
    for (var k = 0; k < 12; k++) {
      ea -= (ea - e * m.sin(ea) - mm) / (1 - e * m.cos(ea));
    }
    final x = a * (m.cos(ea) - e);
    final y = a * m.sqrt(1 - e * e) * m.sin(ea);
    final cO = m.cos(om), sO = m.sin(om), cw = m.cos(w), sw = m.sin(w), ci = m.cos(i), si = m.sin(i);
    return [
      (cO * cw - sO * sw * ci) * x + (-cO * sw - sO * cw * ci) * y,
      (sO * cw + cO * sw * ci) * x + (-sO * sw + cO * cw * ci) * y,
      (sw * si) * x + (cw * si) * y,
    ];
  }
}

({double elevation, double azimuth, double range}) _look(_Model model, double jd, double lat, double lon) {
  final s = model.eci(jd);
  final theta = gmst(jd) * rad;
  final xe = m.cos(theta) * s[0] + m.sin(theta) * s[1];
  final ye = -m.sin(theta) * s[0] + m.cos(theta) * s[1];
  final ze = s[2];
  const re = _Model.re;
  const f = 1 / 298.257223563;
  const e2 = f * (2 - f);
  final phi = lat * rad, lam = lon * rad;
  final n = re / m.sqrt(1 - e2 * m.sin(phi) * m.sin(phi));
  final ox = n * m.cos(phi) * m.cos(lam);
  final oy = n * m.cos(phi) * m.sin(lam);
  final oz = n * (1 - e2) * m.sin(phi);
  final dx = xe - ox, dy = ye - oy, dz = ze - oz;
  final east = -m.sin(lam) * dx + m.cos(lam) * dy;
  final north = -m.sin(phi) * m.cos(lam) * dx - m.sin(phi) * m.sin(lam) * dy + m.cos(phi) * dz;
  final up = m.cos(phi) * m.cos(lam) * dx + m.cos(phi) * m.sin(lam) * dy + m.sin(phi) * dz;
  final range = m.sqrt(dx * dx + dy * dy + dz * dz);
  return (elevation: m.asin((up / range).clamp(-1.0, 1.0)) / rad, azimuth: norm360(m.atan2(east, north) / rad), range: range);
}

bool _sunlit(_Model model, double jd) {
  final s = model.eci(jd);
  final sun = sunEq(jd);
  final ra = sun.ra * rad, dec = sun.dec * rad;
  final ux = m.cos(dec) * m.cos(ra), uy = m.cos(dec) * m.sin(ra), uz = m.sin(dec);
  final along = s[0] * ux + s[1] * uy + s[2] * uz;
  if (along > 0) return true;
  final r2 = s[0] * s[0] + s[1] * s[1] + s[2] * s[2];
  return r2 - along * along > _Model.re * _Model.re;
}

List<SatPass> issPasses(Tle tle, DateTime start, double lat, double lon, {double days = 5, double minElevation = 10}) {
  final model = _Model.from(tle);
  if (model == null) return [];
  final jd0 = julianDate(start);
  const step = 20.0 / 86400;
  final total = (days * 86400 / 20).floor();
  final out = <SatPass>[];
  var inPass = false;
  var riseJd = 0.0, riseAz = 0.0, peakJd = 0.0, peakEl = -90.0, peakAz = 0.0;
  var lit = false;
  var prev = _look(model, jd0, lat, lon);
  for (var k = 1; k <= total; k++) {
    final jd = jd0 + k * step;
    final l = _look(model, jd, lat, lon);
    if (!inPass && l.elevation > 0 && prev.elevation <= 0) {
      inPass = true;
      riseJd = jd;
      riseAz = l.azimuth;
      peakJd = jd;
      peakEl = l.elevation;
      peakAz = l.azimuth;
      lit = false;
    }
    if (inPass) {
      if (l.elevation > peakEl) {
        peakEl = l.elevation;
        peakJd = jd;
        peakAz = l.azimuth;
      }
      final sun = sunEq(jd);
      final sunAlt = horizontal(sun.ra, sun.dec, jd, lat, lon).alt;
      if (l.elevation > 0 && sunAlt < -6 && _sunlit(model, jd)) lit = true;
      if (l.elevation <= 0) {
        if (peakEl >= minElevation) {
          DateTime d(double j) => DateTime.fromMillisecondsSinceEpoch(((j - 2440587.5) * 86400000).round(), isUtc: true).toLocal();
          out.add(SatPass(d(riseJd), d(peakJd), d(jd), peakEl, riseAz, peakAz, l.azimuth, lit));
        }
        inPass = false;
      }
    }
    prev = l;
  }
  return out;
}

Future<Tle?> fetchIss() async {
  final p = await SharedPreferences.getInstance();
  Tle? cached;
  try {
    final s = p.getString('issTLE');
    if (s != null) cached = Tle.fromJson(jsonDecode(s) as Map<String, dynamic>);
  } catch (_) {}
  if (cached != null && DateTime.now().difference(cached.fetched) < const Duration(hours: 6)) return cached;
  try {
    final r = await http
        .get(Uri.parse('https://celestrak.org/NORAD/elements/gp.php?CATNR=25544&FORMAT=TLE'), headers: {'User-Agent': 'GeoTrek/1.0 (app personale non commerciale)'})
        .timeout(const Duration(seconds: 15));
    final t = Tle.parse(r.body);
    if (t != null) {
      await p.setString('issTLE', jsonEncode(t.toJson()));
      return t;
    }
  } catch (_) {}
  return cached;
}
