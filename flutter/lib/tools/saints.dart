import 'dart:convert';
import 'package:flutter/services.dart';

class SaintLife {
  final String id, nome;
  final String? titolo, epoca, patronati, simboli, vita, scritto, fonteScritto;
  SaintLife.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        nome = j['nome'] as String,
        titolo = j['titolo'] as String?,
        epoca = j['epoca'] as String?,
        patronati = j['patronati'] as String?,
        simboli = j['simboli'] as String?,
        vita = j['vita'] as String?,
        scritto = j['scritto'] as String?,
        fonteScritto = j['fonteScritto'] as String?;
}

class Rito {
  final String? titolo, grado;
  Rito(Map<String, dynamic>? j)
      : titolo = j?['titolo'] as String?,
        grado = j?['grado'] as String?;
  bool get isEmpty => titolo == null || titolo!.isEmpty;
}

class SaintDay {
  final String data; // MM-GG
  final Rito novus, vetus;
  final List<String> santi, onomastici;
  final List<String> martirologio, martirologioVetus;

  SaintDay(Map<String, dynamic> j)
      : data = j['data'] as String,
        novus = Rito(j['novus'] as Map<String, dynamic>?),
        vetus = Rito(j['vetus'] as Map<String, dynamic>?),
        santi = _strs(j['santi']),
        onomastici = _strs(j['onomastici']),
        martirologio = _names(j['martirologio']),
        martirologioVetus = _names(j['martirologioVetus']);

  static List<String> _strs(dynamic l) => l == null ? [] : [for (final x in l as List) x.toString()];
  static List<String> _names(dynamic l) =>
      l == null ? [] : [for (final x in l as List) (x as Map)['nome'].toString()];
}

class SaintsCalendar {
  final Map<String, SaintDay> days;
  final Map<String, List<SaintLife>> lives;
  SaintsCalendar(this.days, this.lives);

  static SaintsCalendar? _cache;

  static Future<SaintsCalendar> load() async {
    if (_cache != null) return _cache!;
    final cal = jsonDecode(await rootBundle.loadString('assets/dati/calendario_santi.json')) as Map<String, dynamic>;
    final vit = jsonDecode(await rootBundle.loadString('assets/dati/vite_santi.json')) as Map<String, dynamic>;
    final days = <String, SaintDay>{};
    for (final g in cal['giorni'] as List) {
      final d = SaintDay(g as Map<String, dynamic>);
      days[d.data] = d;
    }
    final lives = <String, List<SaintLife>>{};
    for (final s in vit['santi'] as List) {
      final l = SaintLife.fromJson(s as Map<String, dynamic>);
      final d = (s as Map<String, dynamic>)['data'] as String?;
      if (d != null) lives.putIfAbsent(d, () => []).add(l);
    }
    return _cache = SaintsCalendar(days, lives);
  }

  static String key(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Giorni in cui compare un nome (onomastico), ordinati nell'anno.
  List<String> daysForName(String query) {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return [];
    final out = <String>[];
    final keys = days.keys.toList()..sort();
    for (final k in keys) {
      if (days[k]!.onomastici.any((n) => n.toLowerCase() == q)) out.add(k);
    }
    if (out.isEmpty) {
      for (final k in keys) {
        if (days[k]!.onomastici.any((n) => n.toLowerCase().startsWith(q))) out.add(k);
      }
    }
    return out;
  }
}
