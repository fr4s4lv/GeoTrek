import 'dart:math' as m;

double _sinh(double x) => (m.exp(x) - m.exp(-x)) / 2;
double _cosh(double x) => (m.exp(x) + m.exp(-x)) / 2;
double _atanh(double x) => 0.5 * m.log((1 + x) / (1 - x));

class Utm {
  final int zone;
  final String band;
  final double easting, northing;
  final bool north;
  const Utm(this.zone, this.band, this.easting, this.northing, this.north);
}

const _bands = 'CDEFGHJKLMNPQRSTUVWX';

Utm? utm(double lat, double lon) {
  if (lat < -80 || lat > 84) return null;
  var zone = ((lon + 180) / 6).floor() + 1;
  zone = zone.clamp(1, 60);
  if (lat >= 56 && lat < 64 && lon >= 3 && lon < 12) zone = 32;
  if (lat >= 72 && lat < 84) {
    if (lon >= 0 && lon < 9) {
      zone = 31;
    } else if (lon >= 9 && lon < 21) {
      zone = 33;
    } else if (lon >= 21 && lon < 33) {
      zone = 35;
    } else if (lon >= 33 && lon < 42) {
      zone = 37;
    }
  }
  final lon0 = ((zone - 1) * 6 - 180 + 3).toDouble();
  const a = 6378137.0;
  const f = 1.0 / 298.257223563;
  const k0 = 0.9996;
  const n = f / (2 - f);
  const n2 = n * n, n3 = n2 * n, n4 = n3 * n;
  const bigA = a / (1 + n) * (1 + n2 / 4 + n4 / 64);
  const alphas = [
    n / 2 - 2 * n2 / 3 + 5 * n3 / 16,
    13 * n2 / 48 - 3 * n3 / 5,
    61 * n3 / 240,
  ];
  final phi = lat * m.pi / 180;
  final dl = (lon - lon0) * m.pi / 180;
  final c = 2 * m.sqrt(n) / (1 + n);
  final sinPhi = m.sin(phi);
  final t = _sinh(_atanh(sinPhi) - c * _atanh(c * sinPhi));
  final xiP = m.atan2(t, m.cos(dl));
  final etaP = _atanh(m.sin(dl) / m.sqrt(1 + t * t));
  var xi = xiP, eta = etaP;
  for (var j = 1; j <= 3; j++) {
    final aj = alphas[j - 1];
    xi += aj * m.sin(2 * j * xiP) * _cosh(2 * j * etaP);
    eta += aj * m.cos(2 * j * xiP) * _sinh(2 * j * etaP);
  }
  final easting = 500000 + k0 * bigA * eta;
  var northing = k0 * bigA * xi;
  final north = lat >= 0;
  if (!north) northing += 10000000;
  final bi = ((lat + 80) / 8).floor().clamp(0, _bands.length - 1);
  return Utm(zone, _bands[bi], easting, northing, north);
}

String utmString(double lat, double lon) {
  final u = utm(lat, lon);
  if (u == null) return "Fuori dall'area UTM (oltre 84° N / 80° S)";
  return '${u.zone}${u.band}  ${u.easting.round()} E  ${u.northing.round()} N';
}

String mgrsString(double lat, double lon) {
  final u = utm(lat, lon);
  if (u == null) return 'Non disponibile ai poli';
  const sets = ['ABCDEFGH', 'JKLMNPQR', 'STUVWXYZ'];
  const rows = 'ABCDEFGHJKLMNPQRSTUV';
  final set = (u.zone - 1) % 3;
  final col = ((u.easting / 100000).floor() - 1).clamp(0, 7);
  final rowOffset = u.zone % 2 == 0 ? 5 : 0;
  final row = ((u.northing / 100000).floor() + rowOffset) % 20;
  final e = u.easting.round() % 100000;
  final n = u.northing.round() % 100000;
  return '${u.zone}${u.band} ${sets[set][col]}${rows[row]} ${e.toString().padLeft(5, '0')} ${n.toString().padLeft(5, '0')}';
}

String maidenhead(double lat, double lon) {
  const upper = 'ABCDEFGHIJKLMNOPQR';
  const lower = 'abcdefghijklmnopqrstuvwx';
  final lo = (lon + 180).clamp(0.0, 359.999999);
  final la = (lat + 90).clamp(0.0, 179.999999);
  final fLon = lo ~/ 20, fLat = la ~/ 10;
  final sLon = (lo - fLon * 20) ~/ 2;
  final sLat = (la - fLat * 10).floor();
  final subLon = ((lo - fLon * 20 - sLon * 2) * 12).floor();
  final subLat = ((la - fLat * 10 - sLat) * 24).floor();
  return '${upper[fLon]}${upper[fLat]}$sLon$sLat${lower[subLon.clamp(0, 23)]}${lower[subLat.clamp(0, 23)]}';
}

String plusCode(double lat, double lon) {
  const alphabet = '23456789CFGHJMPQRVWX';
  final la = (lat + 90).clamp(0.0, 180 - 1e-9);
  final lo = (lon + 180).clamp(0.0, 360 - 1e-9);
  var latInt = (la * 8000).floor();
  var lonInt = (lo * 8000).floor();
  final latD = List.filled(5, 0), lonD = List.filled(5, 0);
  for (var i = 4; i >= 0; i--) {
    latD[i] = latInt % 20;
    lonD[i] = lonInt % 20;
    latInt ~/= 20;
    lonInt ~/= 20;
  }
  final b = StringBuffer();
  for (var i = 0; i < 5; i++) {
    b.write(alphabet[latD[i]]);
    b.write(alphabet[lonD[i]]);
    if (i == 3) b.write('+');
  }
  return b.toString();
}

String _dm(double v, String plus, String minus) {
  final hemi = v >= 0 ? plus : minus;
  final a = v.abs();
  final d = a.floor();
  final mm = (a - d) * 60;
  return "$d° ${mm.toStringAsFixed(3).padLeft(6, '0')}′ $hemi";
}

String _dms(double v, String plus, String minus) {
  final hemi = v >= 0 ? plus : minus;
  final a = v.abs();
  var d = a.floor();
  var mi = ((a - d) * 60).floor();
  var s = ((a - d) * 60 - mi) * 60;
  if (s >= 59.995) {
    s = 0;
    mi++;
  }
  if (mi >= 60) {
    mi = 0;
    d++;
  }
  return "$d° $mi′ ${s.toStringAsFixed(2)}″ $hemi";
}

List<(String, String)> allFormats(double lat, double lon) => [
      ('Gradi decimali', '${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}'),
      ('Gradi, primi, secondi', '${_dms(lat, 'N', 'S')}  ${_dms(lon, 'E', 'O')}'),
      ('Gradi e minuti decimali', '${_dm(lat, 'N', 'S')}  ${_dm(lon, 'E', 'O')}'),
      ('UTM (WGS 84)', utmString(lat, lon)),
      ('MGRS / NATO', mgrsString(lat, lon)),
      ('Plus Code', plusCode(lat, lon)),
      ('Locatore Maidenhead', maidenhead(lat, lon)),
    ];

String mapsLink(double lat, double lon) => 'https://www.google.com/maps?q=${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';
