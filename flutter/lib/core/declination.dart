import 'dart:math' as m;
import 'wmm_data.dart';

/// Declinazione magnetica (gradi, positiva a est) dal modello WMM2025, valida per il 2025–2030.
class Declination {
  static List<List<double>>? _c;

  static List<List<double>> _coeffs() => _c ??= [
        for (final l in wmm2025.trim().split('\n'))
          [for (final p in l.trim().split(RegExp(r'\s+'))) double.parse(p)]
      ];

  static double at(double lat, double lon, {double altKm = 0, DateTime? when}) {
    const a = 6378.137, f = 1 / 298.257223563, re = 6371.2;
    final e2 = f * (2 - f);
    final d = when ?? DateTime.now();
    final year = d.year + (d.difference(DateTime(d.year)).inHours) / (24 * (DateTime(d.year + 1).difference(DateTime(d.year)).inDays));
    final ph = lat * m.pi / 180, la = lon * m.pi / 180;
    final rc = a / m.sqrt(1 - e2 * m.sin(ph) * m.sin(ph));
    final p = (rc + altKm) * m.cos(ph), z = (rc * (1 - e2) + altKm) * m.sin(ph);
    final r = m.sqrt(p * p + z * z);
    final phc = m.asin(z / r);
    final th = m.pi / 2 - phc;
    final st = m.sin(th), ct = m.cos(th);
    const n = 12;
    final pn = List.generate(n + 1, (_) => List<double>.filled(n + 1, 0));
    final dp = List.generate(n + 1, (_) => List<double>.filled(n + 1, 0));
    pn[0][0] = 1;
    for (var i = 1; i <= n; i++) {
      for (var j = 0; j <= i; j++) {
        if (i == j) {
          pn[i][j] = st * pn[i - 1][j - 1];
          dp[i][j] = st * dp[i - 1][j - 1] + ct * pn[i - 1][j - 1];
        } else if (i == 1 && j == 0) {
          pn[i][j] = ct * pn[0][0];
          dp[i][j] = ct * dp[0][0] - st * pn[0][0];
        } else {
          final k = ((i - 1) * (i - 1) - j * j) / ((2 * i - 1) * (2 * i - 3));
          final p1 = i >= 2 ? pn[i - 2][j] : 0.0, d1 = i >= 2 ? dp[i - 2][j] : 0.0;
          pn[i][j] = ct * pn[i - 1][j] - k * p1;
          dp[i][j] = ct * dp[i - 1][j] - st * pn[i - 1][j] - k * d1;
        }
      }
    }
    final s = List.generate(n + 1, (_) => List<double>.filled(n + 1, 0));
    s[0][0] = 1;
    for (var i = 1; i <= n; i++) {
      s[i][0] = s[i - 1][0] * (2 * i - 1) / i;
      for (var j = 1; j <= i; j++) {
        s[i][j] = s[i][j - 1] * m.sqrt((i - j + 1) * (j == 1 ? 2 : 1) / (i + j));
      }
    }
    final dt = year - 2025.0;
    var xp = 0.0, yp = 0.0, zp = 0.0;
    for (final row in _coeffs()) {
      final i = row[0].toInt(), j = row[1].toInt();
      final fr = m.pow(re / r, i + 2).toDouble();
      final gg = row[2] + dt * row[4], hh = row[3] + dt * row[5];
      final pp = pn[i][j] * s[i][j], dd = dp[i][j] * s[i][j];
      final cm = m.cos(j * la), sm = m.sin(j * la);
      xp += fr * (gg * cm + hh * sm) * dd;
      yp += fr * j * (gg * sm - hh * cm) * pp / m.cos(phc);
      zp -= fr * (i + 1) * (gg * cm + hh * sm) * pp;
    }
    final psi = phc - ph;
    final x = xp * m.cos(psi) - zp * m.sin(psi);
    return m.atan2(yp, x) * 180 / m.pi;
  }
}
