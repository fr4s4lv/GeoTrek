import 'dart:math' as m;
import 'astro.dart';
import 'moon.dart';
import 'planets.dart';

// Posizione della Luna con più termini (serie di Meeus), per le eclissi.
({double lon, double lat, double parallax}) preciseMoon(double jd) {
  final t = (jd - 2451545.0) / 36525;
  final d = (297.8502 + 445267.1115 * t) * rad;
  final mm = (357.5291 + 35999.0503 * t) * rad;
  final mp = (134.9634 + 477198.8676 * t) * rad;
  final f = (93.2721 + 483202.0175 * t) * rad;
  double s(double x) => m.sin(x);
  double c(double x) => m.cos(x);
  var lon = 218.3165 + 481267.8813 * t;
  lon += 6.288774 * s(mp) + 1.274027 * s(2 * d - mp) + 0.658314 * s(2 * d);
  lon += 0.213618 * s(2 * mp) - 0.185116 * s(mm) - 0.114332 * s(2 * f);
  lon += 0.058793 * s(2 * d - 2 * mp) + 0.057066 * s(2 * d - mm - mp) + 0.053322 * s(2 * d + mp);
  lon += 0.045758 * s(2 * d - mm) - 0.040923 * s(mm - mp) - 0.034720 * s(d) - 0.030383 * s(mm + mp);
  var lat = 5.128122 * s(f) + 0.280602 * s(mp + f) + 0.277693 * s(mp - f);
  lat += 0.173238 * s(2 * d - f) + 0.055413 * s(2 * d + f - mp) + 0.046272 * s(2 * d - f - mp);
  lat += 0.032573 * s(2 * d + f) + 0.017198 * s(2 * mp + f) + 0.009266 * s(2 * d + mp - f);
  lat += 0.008823 * s(2 * mp - f) + 0.008247 * s(2 * d - mm - f) + 0.004324 * s(2 * d - 2 * mp - f);
  var par = 0.9508 + 0.0518 * c(mp) + 0.0095 * c(2 * d - mp);
  par += 0.0078 * c(2 * d) + 0.0028 * c(2 * mp);
  return (lon: norm360(lon), lat: lat, parallax: par);
}

double sunLongitude(double jd) {
  final n = jd - 2451545.0;
  final l = norm360(280.460 + 0.9856474 * n);
  final g = norm360(357.528 + 0.9856003 * n) * rad;
  return norm360(l + 1.915 * m.sin(g) + 0.020 * m.sin(2 * g));
}

double sunAnomaly(double jd) => norm360(357.528 + 0.9856003 * (jd - 2451545.0)) * rad;

double preciseElongation(double jd) => norm360(preciseMoon(jd).lon - sunLongitude(jd));

DateTime dateFromJd(double jd) => DateTime.fromMillisecondsSinceEpoch(((jd - 2440587.5) * 86400000).round(), isUtc: true).toLocal();

class SkyEclipse {
  final bool solar;
  final DateTime date;
  final String type;
  final double gamma;
  final bool? visibleHere; // solo per eclissi di Luna
  const SkyEclipse(this.solar, this.date, this.type, this.gamma, this.visibleHere);
  String get title => solar ? 'Eclissi di Sole $type' : 'Eclissi di Luna $type';
}

SkyEclipse? _classify(double jd, bool solar, double lat, double lon) {
  final mo = preciseMoon(jd);
  final beta = mo.lat.abs();
  final par = mo.parallax;
  final sunR = 0.2666 * (1 + 0.0167 * m.cos(sunAnomaly(jd)));
  final moonR = 0.2725 * par;
  final date = dateFromJd(jd);
  final gamma = (mo.lat >= 0 ? 1 : -1) * beta / par;
  if (solar) {
    if (!(beta < par * 1.2725 + 0.2642)) return null;
    final central = gamma.abs() < 0.995;
    final type = central ? (moonR > sunR ? 'totale' : 'anulare') : 'parziale';
    return SkyEclipse(true, date, type, gamma, null);
  }
  final penumbra = 1.02 * (par + 0.0024 + sunR);
  final umbra = 1.02 * (par + 0.0024 - sunR);
  if (!(beta < penumbra + moonR)) return null;
  final String type;
  if (beta < umbra - moonR) {
    type = 'totale';
  } else if (beta < umbra + moonR) {
    type = 'parziale';
  } else {
    type = 'penombrale';
  }
  final me = moonEq(jd);
  final h = horizontal(me.ra, me.dec, jd, lat, lon);
  return SkyEclipse(false, date, type, gamma, h.alt > 0);
}

List<SkyEclipse> upcomingEclipses(DateTime start, double lat, double lon, {int years = 6}) {
  final out = <SkyEclipse>[];
  final jd0 = julianDate(start);
  final end = jd0 + 365.25 * years;
  for (final target in [0.0, 180.0]) {
    var jd = jd0;
    var prev = wrap180(preciseElongation(jd) - target);
    while (jd < end) {
      final next = jd + 0.25;
      final cur = wrap180(preciseElongation(next) - target);
      if (prev < 0 && cur >= 0 && prev.abs() < 30) {
        var lo = jd, hi = next;
        for (var k = 0; k < 26; k++) {
          final mid = (lo + hi) / 2;
          if (wrap180(preciseElongation(mid) - target) < 0) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        final e = _classify(hi, target == 0, lat, lon);
        if (e != null) out.add(e);
      }
      prev = cur;
      jd = next;
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

// ---- Congiunzioni ----

class SkyConjunction {
  final DateTime date;
  final String a, b;
  final double separation, elongation;
  const SkyConjunction(this.date, this.a, this.b, this.separation, this.elongation);
  String get note => elongation < 15 ? 'troppo vicina al Sole' : 'osservabile';
}

double _sep(Equ a, Equ b) {
  final c = m.sin(a.dec * rad) * m.sin(b.dec * rad) + m.cos(a.dec * rad) * m.cos(b.dec * rad) * m.cos((a.ra - b.ra) * rad);
  return m.acos(c.clamp(-1.0, 1.0)) / rad;
}

Equ _bodyEq(String id, double jd) {
  switch (id) {
    case 'moon':
      return moonEq(jd);
    default:
      return planetEq(Planet.values.firstWhere((p) => p.name == id), jd);
  }
}

List<SkyConjunction> upcomingConjunctions(DateTime start, {int days = 240}) {
  const bodies = [
    ('moon', 'Luna'), ('mercury', 'Mercurio'), ('venus', 'Venere'), ('mars', 'Marte'), ('jupiter', 'Giove'), ('saturn', 'Saturno'),
  ];
  const step = 3.0 / 24;
  final jd0 = julianDate(start);
  final n = (days / step).floor();
  final series = List.generate(bodies.length, (_) => <Equ>[]);
  final sunSep = List.generate(bodies.length, (_) => <double>[]);
  for (var k = 0; k <= n; k++) {
    final jd = jd0 + k * step;
    final sun = sunEq(jd);
    for (var i = 0; i < bodies.length; i++) {
      final p = _bodyEq(bodies[i].$1, jd);
      series[i].add(p);
      sunSep[i].add(_sep(p, sun));
    }
  }
  final out = <SkyConjunction>[];
  for (var i = 0; i < bodies.length; i++) {
    for (var j = i + 1; j < bodies.length; j++) {
      final limit = i == 0 ? 4.0 : 3.0;
      final seps = [for (var k = 0; k <= n; k++) _sep(series[i][k], series[j][k])];
      for (var k = 1; k < n; k++) {
        if (!(seps[k] <= seps[k - 1] && seps[k] < seps[k + 1] && seps[k] < limit)) continue;
        var bestJd = jd0 + k * step;
        var best = seps[k];
        for (var q = -18; q <= 18; q++) {
          final jd = jd0 + k * step + q / 144;
          final sp = _sep(_bodyEq(bodies[i].$1, jd), _bodyEq(bodies[j].$1, jd));
          if (sp < best) {
            best = sp;
            bestJd = jd;
          }
        }
        if (best >= limit) continue;
        out.add(SkyConjunction(dateFromJd(bestJd), bodies[i].$2, bodies[j].$2, best, m.min(sunSep[i][k], sunSep[j][k])));
      }
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

// ---- Sciami meteorici ----

class MeteorShower {
  final String id, name, parent, note;
  final int month, day, zhr;
  final double ra, dec;
  const MeteorShower(this.id, this.name, this.month, this.day, this.zhr, this.ra, this.dec, this.parent, this.note);

  DateTime peak(int year) => DateTime(year, month, day, 3);

  DateTime nextPeak(DateTime d) {
    final today = DateTime(d.year, d.month, d.day);
    final p = peak(d.year);
    if (!DateTime(p.year, p.month, p.day).isBefore(today)) return p;
    return peak(d.year + 1);
  }
}

const meteorShowers = <MeteorShower>[
  MeteorShower('qua', 'Quadrantidi', 1, 3, 80, 230, 49, 'asteroide 2003 EH1', 'Picco breve, di poche ore: conta molto l\'orario.'),
  MeteorShower('lir', 'Liridi', 4, 22, 18, 271, 34, 'cometa Thatcher', 'Attività modesta, con qualche bolide improvviso.'),
  MeteorShower('eta', 'Eta Aquaridi', 5, 6, 50, 338, -1, 'cometa di Halley', 'Meglio dall\'emisfero sud; in Italia si osservano poco prima dell\'alba.'),
  MeteorShower('sda', 'Delta Aquaridi sud', 7, 30, 25, 340, -16, 'cometa 96P/Machholz', 'Meteore deboli e lente, per un cielo molto buio.'),
  MeteorShower('per', 'Perseidi', 8, 12, 100, 48, 58, 'cometa Swift-Tuttle', 'Le «lacrime di San Lorenzo»: lo sciame più popolare dell\'estate.'),
  MeteorShower('dra', 'Draconidi', 10, 8, 10, 262, 54, 'cometa Giacobini-Zinner', 'Di solito debole, ma in certi anni dà vere tempeste di meteore. Si vede in prima serata.'),
  MeteorShower('ori', 'Orionidi', 10, 21, 20, 95, 16, 'cometa di Halley', 'Meteore veloci, con scie persistenti.'),
  MeteorShower('tau', 'Tauridi sud', 11, 5, 5, 52, 14, 'cometa Encke', 'Poche ma lente e spesso brillanti: bolidi spettacolari.'),
  MeteorShower('leo', 'Leonidi', 11, 17, 15, 152, 22, 'cometa Tempel-Tuttle', 'Meteore molto veloci; ogni 33 anni circa possono dare tempeste.'),
  MeteorShower('gem', 'Geminidi', 12, 14, 150, 112, 33, 'asteroide 3200 Phaethon', 'Il più ricco dell\'anno: visibile dalla sera, con molte meteore luminose.'),
  MeteorShower('urs', 'Ursidi', 12, 22, 10, 217, 76, 'cometa Tuttle', 'Sciame di fine anno, visibile tutta la notte nel Nord.'),
];

String moonNote(double illumination) {
  if (illumination < 0.25) return 'Luna quasi assente: condizioni ottime';
  if (illumination < 0.6) return 'Luna presente ma tollerabile';
  return 'Luna molto luminosa: vedrai solo le meteore più brillanti';
}

double moonLight(DateTime d) => moonState(d).illumination;
