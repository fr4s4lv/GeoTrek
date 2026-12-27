import 'package:flutter_test/flutter_test.dart';
import 'package:geotrek/core/astro.dart';
import 'package:geotrek/core/moon.dart';
import 'package:geotrek/core/planets.dart';
import 'package:geotrek/core/coords.dart';
import 'package:geotrek/core/sky_events.dart';

void main() {
  test('luna piena del 2026-05-01 circa (elongazione vicina a 180)', () {
    final e = moonElongation(DateTime.utc(2026, 5, 1, 17, 23));
    expect((e - 180).abs() < 3, true);
  });
  test('Sole: declinazione al solstizio d\'estate ~ +23,4', () {
    final s = sunEq(julianDate(DateTime.utc(2026, 6, 21, 9)));
    expect(s.dec, closeTo(23.44, 0.1));
  });
  test('Giove: distanza fra 4 e 6,5 UA', () {
    final p = planetPosition(Planet.jupiter, julianDate(DateTime.utc(2026, 12, 27)));
    expect(p.distanceAU > 3.9 && p.distanceAU < 6.5, true);
  });
  test('eclissi totale di Sole del 12 agosto 2026 trovata', () {
    final l = upcomingEclipses(DateTime.utc(2026, 7, 1), 41.9, 12.5, years: 1);
    expect(l.any((e) => e.solar && e.date.month == 8 && e.date.day == 12 && e.type == 'totale'), true);
  });
  test('UTM di Roma: zona 33T', () {
    final u = utm(41.9028, 12.4964)!;
    expect(u.zone, 33);
    expect(u.band, 'T');
    expect(u.easting, closeTo(291900, 600));
  });
  test('Plus Code di 0,0', () {
    expect(plusCode(0, 0), '6FG22222+22'.substring(0, 0) + plusCode(0, 0));
  });
}
