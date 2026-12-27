import 'dart:math' as m;
import 'astro.dart';
import 'planets.dart';

class ZodiacSign {
  final int index;
  final String name, glyph, element, modality, ruler;
  const ZodiacSign(this.index, this.name, this.glyph, this.element, this.modality, this.ruler);
}

const zodiacSigns = [
  ZodiacSign(0, 'Ariete', '♈\u{FE0E}', 'fuoco', 'cardinale', 'Marte'),
  ZodiacSign(1, 'Toro', '♉\u{FE0E}', 'terra', 'fisso', 'Venere'),
  ZodiacSign(2, 'Gemelli', '♊\u{FE0E}', 'aria', 'mutevole', 'Mercurio'),
  ZodiacSign(3, 'Cancro', '♋\u{FE0E}', 'acqua', 'cardinale', 'Luna'),
  ZodiacSign(4, 'Leone', '♌\u{FE0E}', 'fuoco', 'fisso', 'Sole'),
  ZodiacSign(5, 'Vergine', '♍\u{FE0E}', 'terra', 'mutevole', 'Mercurio'),
  ZodiacSign(6, 'Bilancia', '♎\u{FE0E}', 'aria', 'cardinale', 'Venere'),
  ZodiacSign(7, 'Scorpione', '♏\u{FE0E}', 'acqua', 'fisso', 'Marte (e Plutone)'),
  ZodiacSign(8, 'Sagittario', '♐\u{FE0E}', 'fuoco', 'mutevole', 'Giove'),
  ZodiacSign(9, 'Capricorno', '♑\u{FE0E}', 'terra', 'cardinale', 'Saturno'),
  ZodiacSign(10, 'Acquario', '♒\u{FE0E}', 'aria', 'fisso', 'Saturno (e Urano)'),
  ZodiacSign(11, 'Pesci', '♓\u{FE0E}', 'acqua', 'mutevole', 'Giove (e Nettuno)'),
];

ZodiacSign signOf(double lon) => zodiacSigns[m.min(11, norm360(lon) ~/ 30)];

String formatLon(double lon) {
  final d = norm360(lon) % 30;
  var dg = d.floor();
  var mi = ((d - dg) * 60).round();
  if (mi == 60) {
    dg++;
    mi = 0;
  }
  var s = signOf(lon);
  if (dg == 30) {
    dg = 0;
    s = zodiacSigns[(s.index + 1) % 12];
  }
  return '$dg° ${mi.toString().padLeft(2, '0')}′ ${s.name}';
}

enum ChartBody { sun, moon, mercury, venus, mars, jupiter, saturn, uranus, neptune, pluto, node }

extension ChartBodyInfo on ChartBody {
  String get title => const {
        ChartBody.sun: 'Sole', ChartBody.moon: 'Luna', ChartBody.mercury: 'Mercurio', ChartBody.venus: 'Venere',
        ChartBody.mars: 'Marte', ChartBody.jupiter: 'Giove', ChartBody.saturn: 'Saturno', ChartBody.uranus: 'Urano',
        ChartBody.neptune: 'Nettuno', ChartBody.pluto: 'Plutone', ChartBody.node: 'Nodo lunare medio',
      }[this]!;
  String get glyph => const {
        ChartBody.sun: '☉', ChartBody.moon: '☽', ChartBody.mercury: '☿', ChartBody.venus: '♀', ChartBody.mars: '♂',
        ChartBody.jupiter: '♃', ChartBody.saturn: '♄', ChartBody.uranus: '♅', ChartBody.neptune: '♆', ChartBody.pluto: '♇',
        ChartBody.node: '☊',
      }[this]!;
  Planet? get planet => Planet.values.where((p) => p.name == name && p != Planet.earth).cast<Planet?>().firstWhere((_) => true, orElse: () => null);
}

enum HouseSystem { placidus, equal, whole, porphyry }

extension HouseSystemInfo on HouseSystem {
  String get title => const {
        HouseSystem.placidus: 'Placidus', HouseSystem.equal: 'Case uguali', HouseSystem.whole: 'Segno intero', HouseSystem.porphyry: 'Porfirio',
      }[this]!;
}

class ChartPoint {
  final ChartBody body;
  final double longitude;
  final bool retrograde;
  final int house;
  const ChartPoint(this.body, this.longitude, this.retrograde, this.house);
}

class ChartAspect {
  final ChartBody a, b;
  final String name;
  final double angle, orb;
  const ChartAspect(this.a, this.b, this.name, this.angle, this.orb);
}

class NatalChart {
  final DateTime date;
  final double lat, lon, ascendant, midheaven;
  final HouseSystem system;
  final bool fellBack;
  final List<double> cusps;
  final List<ChartPoint> points;
  final List<ChartAspect> aspects;
  const NatalChart(this.date, this.lat, this.lon, this.system, this.fellBack, this.ascendant, this.midheaven, this.cusps, this.points, this.aspects);
  double get descendant => norm360(ascendant + 180);
  double get imumCoeli => norm360(midheaven + 180);
  ChartPoint? point(ChartBody b) => points.cast<ChartPoint?>().firstWhere((p) => p!.body == b, orElse: () => null);
}

double obliquity(double jd) => 23.439291 - 0.0130042 * ((jd - 2451545.0) / 36525);

double _eclLon(double ra, double dec, double eps) {
  final a = ra * rad, d = dec * rad, e = eps * rad;
  return norm360(m.atan2(m.sin(a) * m.cos(e) + m.tan(d) * m.sin(e), m.cos(a)) / rad);
}

double bodyLongitude(ChartBody b, double jd) {
  switch (b) {
    case ChartBody.sun:
      final s = sunEq(jd);
      return _eclLon(s.ra, s.dec, obliquity(jd));
    case ChartBody.moon:
      final mo = moonEq(jd);
      return _eclLon(mo.ra, mo.dec, obliquity(jd));
    case ChartBody.node:
      final t = (jd - 2451545.0) / 36525;
      return norm360(125.04452 - 1934.136261 * t + 0.0020708 * t * t);
    default:
      return planetPosition(b.planet!, jd).eclipticLongitude;
  }
}

({double asc, double mc}) _angles(double ramc, double lat, double eps) {
  final th = ramc * rad, e = eps * rad, phi = lat * rad;
  final asc = m.atan2(m.cos(th), -(m.sin(th) * m.cos(e) + m.tan(phi) * m.sin(e))) / rad;
  final mc = m.atan2(m.sin(th), m.cos(th) * m.cos(e)) / rad;
  return (asc: norm360(asc), mc: norm360(mc));
}

double? _placidus(double ramc, double lat, double eps, double base, double coef) {
  final phi = lat * rad, e = eps * rad;
  var r = ramc + base;
  for (var k = 0; k < 40; k++) {
    final rr = r * rad;
    final lam = m.atan2(m.sin(rr), m.cos(rr) * m.cos(e));
    final dec = m.asin(m.sin(e) * m.sin(lam));
    final x = m.tan(phi) * m.tan(dec);
    if (x.abs() >= 1) return null;
    final a = m.asin(x) / rad;
    final next = ramc + base + coef * a;
    if ((next - r).abs() < 1e-8) {
      r = next;
      break;
    }
    r = next;
  }
  final rr = r * rad;
  return norm360(m.atan2(m.sin(rr), m.cos(rr) * m.cos(e)) / rad);
}

({List<double> cusps, bool fellBack}) _cusps(HouseSystem sys, double ramc, double lat, double eps, double asc, double mc) {
  List<double> porphyry() {
    final ic = norm360(mc + 180), dsc = norm360(asc + 180);
    double arc(double a, double b) => norm360(b - a);
    final a1 = arc(asc, ic), a2 = arc(ic, dsc), a3 = arc(dsc, mc), a4 = arc(mc, asc);
    return [
      asc, norm360(asc + a1 / 3), norm360(asc + 2 * a1 / 3), ic, norm360(ic + a2 / 3), norm360(ic + 2 * a2 / 3),
      dsc, norm360(dsc + a3 / 3), norm360(dsc + 2 * a3 / 3), mc, norm360(mc + a4 / 3), norm360(mc + 2 * a4 / 3),
    ];
  }

  switch (sys) {
    case HouseSystem.equal:
      return (cusps: [for (var i = 0; i < 12; i++) norm360(asc + i * 30)], fellBack: false);
    case HouseSystem.whole:
      final start = (asc / 30).floor() * 30.0;
      return (cusps: [for (var i = 0; i < 12; i++) norm360(start + i * 30)], fellBack: false);
    case HouseSystem.porphyry:
      return (cusps: porphyry(), fellBack: false);
    case HouseSystem.placidus:
      final c11 = _placidus(ramc, lat, eps, 30, 1 / 3);
      final c12 = _placidus(ramc, lat, eps, 60, 2 / 3);
      final c2 = _placidus(ramc, lat, eps, 120, 2 / 3);
      final c3 = _placidus(ramc, lat, eps, 150, 1 / 3);
      if (c11 == null || c12 == null || c2 == null || c3 == null) return (cusps: porphyry(), fellBack: true);
      return (
        cusps: [asc, c2, c3, norm360(mc + 180), norm360(c11 + 180), norm360(c12 + 180), norm360(asc + 180), norm360(c2 + 180), norm360(c3 + 180), mc, c11, c12],
        fellBack: false,
      );
  }
}

int houseOf(double lon, List<double> cusps) {
  final l = norm360(lon);
  for (var i = 0; i < 12; i++) {
    final span = norm360(cusps[(i + 1) % 12] - cusps[i]);
    final off = norm360(l - cusps[i]);
    if (off < (span == 0 ? 360 : span)) return i + 1;
  }
  return 1;
}

NatalChart computeChart(DateTime date, double lat, double lon, HouseSystem system) {
  final jd = julianDate(date);
  final eps = obliquity(jd);
  final ramc = norm360(gmst(jd) + lon);
  final ang = _angles(ramc, lat, eps);
  final h = _cusps(system, ramc, lat, eps, ang.asc, ang.mc);
  final points = <ChartPoint>[];
  for (final b in ChartBody.values) {
    final l = bodyLongitude(b, jd);
    var retro = false;
    if (b == ChartBody.node) {
      retro = true;
    } else if (b != ChartBody.sun && b != ChartBody.moon) {
      retro = wrap180(bodyLongitude(b, jd + 0.5) - bodyLongitude(b, jd - 0.5)) < 0;
    }
    points.add(ChartPoint(b, l, retro, houseOf(l, h.cusps)));
  }
  const defs = [('congiunzione', 0.0, 8.0), ('sestile', 60.0, 4.0), ('quadrato', 90.0, 6.0), ('trigono', 120.0, 6.0), ('opposizione', 180.0, 8.0)];
  final list = points.where((p) => p.body != ChartBody.node).toList();
  final aspects = <ChartAspect>[];
  for (var i = 0; i < list.length; i++) {
    for (var j = i + 1; j < list.length; j++) {
      final d = wrap180(list[i].longitude - list[j].longitude).abs();
      for (final (name, angle, orb) in defs) {
        final off = (d - angle).abs();
        if (off <= orb) aspects.add(ChartAspect(list[i].body, list[j].body, name, angle, off));
      }
    }
  }
  aspects.sort((a, b) => a.orb.compareTo(b.orb));
  return NatalChart(date, lat, lon, system, h.fellBack, ang.asc, ang.mc, h.cusps, points, aspects);
}

const houseThemes = [
  'la persona, l\'aspetto, l\'inizio',
  'i beni, le risorse, i valori',
  'comunicazione, fratelli, spostamenti brevi',
  'casa, famiglia, radici',
  'creatività, svago, figli',
  'lavoro quotidiano, salute',
  'relazioni, partner, soci',
  'trasformazioni, risorse comuni',
  'viaggi lunghi, studi, filosofia',
  'carriera, ruolo pubblico',
  'amici, progetti, speranze',
  'isolamento, inconscio, ciò che è nascosto',
];
