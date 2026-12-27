import 'package:flutter_test/flutter_test.dart';
import 'package:geotrek/tools/units_data.dart';

void main() {
  test('1 miglio nautico = 1852 m', () {
    final len = unitCategories.firstWhere((c) => c.id == 'length');
    final nmi = len.units.firstWhere((u) => u.id == 'nmi');
    expect(nmi.toBase(1), closeTo(1852, 1e-9));
  });
  test('0 °C = 32 °F', () {
    final t = unitCategories.firstWhere((c) => c.id == 'temperature');
    final c = t.units.firstWhere((u) => u.id == 'c');
    final f = t.units.firstWhere((u) => u.id == 'f');
    expect(f.fromBase(c.toBase(0)), closeTo(32, 1e-9));
  });
}
