import 'dart:convert';
import 'package:http/http.dart' as http;

class PressureSeries {
  final List<DateTime> times;
  final List<double> hpa; // pressione ridotta al livello del mare
  final double? surface; // pressione alla quota del luogo (adesso)
  final int nowIndex;
  PressureSeries(this.times, this.hpa, this.surface, this.nowIndex);

  /// Variazione (hPa) nelle ultime [hours] ore fino a adesso.
  double? change(int hours) {
    final i = nowIndex - hours;
    if (i < 0 || nowIndex >= hpa.length) return null;
    return hpa[nowIndex] - hpa[i];
  }
}

Future<PressureSeries?> fetchPressure(double lat, double lon, {int pastHours = 48}) async {
  try {
    final uri = Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=${lat.toStringAsFixed(4)}&longitude=${lon.toStringAsFixed(4)}'
        '&current=surface_pressure,pressure_msl&hourly=pressure_msl&past_hours=$pastHours&forecast_hours=24&timezone=auto');
    final r = await http.get(uri).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final h = j['hourly'] as Map<String, dynamic>;
    final times = [for (final t in h['time'] as List) DateTime.parse(t as String)];
    final vals = [for (final v in h['pressure_msl'] as List) (v as num?)?.toDouble() ?? double.nan];
    final cur = (j['current'] as Map<String, dynamic>);
    final curTime = DateTime.parse(cur['time'] as String);
    var idx = 0;
    for (var i = 0; i < times.length; i++) {
      if (!times[i].isAfter(curTime)) idx = i;
    }
    return PressureSeries(times, vals, (cur['surface_pressure'] as num?)?.toDouble(), idx);
  } catch (_) {
    return null;
  }
}

/// Avviso se la pressione cala in fretta (ultime 3 ore), altrimenti null.
({String title, String text, bool severe})? dropAlert(double? change3h) {
  if (change3h == null) return null;
  if (change3h <= -6) return (title: 'Calo molto rapido della pressione', text: 'Oltre 6 hPa in 3 ore: è il segnale di un peggioramento forte e vicino (temporale, vento, burrasca). Se sei all\'aperto, valuta di tornare o cercare riparo.', severe: true);
  if (change3h <= -3) return (title: 'La pressione sta calando in fretta', text: 'Circa ${(-change3h).toStringAsFixed(1).replaceAll('.', ',')} hPa in 3 ore: il tempo tende a peggiorare nelle prossime ore.', severe: false);
  return null;
}

class PressureUnit {
  final String symbol;
  final double perHpa;
  final int decimals;
  const PressureUnit(this.symbol, this.perHpa, this.decimals);
  String format(double hpa) => (hpa * perHpa).toStringAsFixed(decimals).replaceAll('.', ',');
}

const pressureUnits = [
  PressureUnit('hPa', 1, 1),
  PressureUnit('mbar', 1, 1),
  PressureUnit('mmHg', 0.750062, 1),
  PressureUnit('inHg', 0.0295300, 2),
  PressureUnit('kPa', 0.1, 2),
  PressureUnit('atm', 0.000986923, 4),
  PressureUnit('psi', 0.0145038, 3),
];

/// Giudizio sintetico sul tempo dalla tendenza (regole semplificate stile Zambretti).
({String title, String text}) outlook(double? change3h, double? msl) {
  final p = msl ?? 1013;
  if (change3h == null) return (title: 'Tendenza non disponibile', text: 'Servono almeno tre ore di dati.');
  if (change3h <= -6) return (title: 'Peggioramento rapido', text: 'Pressione in forte calo: possibili temporali, vento forte o piogge intense nelle prossime ore.');
  if (change3h <= -3) return (title: 'Peggioramento', text: 'Pressione in calo: aumento della nuvolosità e probabili precipitazioni.');
  if (change3h <= -1) return (title: 'Tempo in lieve peggioramento', text: p < 1010 ? 'Cielo coperto, possibili piogge deboli.' : 'Nuvolosità in aumento, ma senza grandi cambiamenti.');
  if (change3h < 1) return (title: 'Tempo stabile', text: p > 1020 ? 'Condizioni stabili e in genere buone.' : (p < 1005 ? 'Variabile, con possibili schiarite o piovaschi.' : 'Condizioni stabili.'));
  if (change3h < 3) return (title: 'Tempo in miglioramento', text: 'Pressione in lieve aumento: tendenza a schiarite.');
  if (change3h < 6) return (title: 'Miglioramento', text: 'Pressione in aumento: il tempo migliora, con cielo più sereno e possibile vento.');
  return (title: 'Miglioramento rapido', text: 'Forte aumento di pressione: arrivo di aria fredda e secca, vento sostenuto.');
}
