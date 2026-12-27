import 'dart:math' as m;

double distanceM(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371008.8;
  final p1 = lat1 * m.pi / 180, p2 = lat2 * m.pi / 180;
  final dp = p2 - p1, dl = (lon2 - lon1) * m.pi / 180;
  final a = m.pow(m.sin(dp / 2), 2) + m.cos(p1) * m.cos(p2) * m.pow(m.sin(dl / 2), 2);
  return 2 * r * m.asin(m.sqrt(a));
}

/// Direzione iniziale (0–360, dal nord) dal punto 1 al punto 2.
double bearingDeg(double lat1, double lon1, double lat2, double lon2) {
  final p1 = lat1 * m.pi / 180, p2 = lat2 * m.pi / 180, dl = (lon2 - lon1) * m.pi / 180;
  final y = m.sin(dl) * m.cos(p2);
  final x = m.cos(p1) * m.sin(p2) - m.sin(p1) * m.cos(p2) * m.cos(dl);
  return (m.atan2(y, x) * 180 / m.pi + 360) % 360;
}

String distText(double meters) => meters >= 1000 ? '${(meters / 1000).toStringAsFixed(meters >= 10000 ? 1 : 2).replaceAll('.', ',')} km' : '${meters.round()} m';
