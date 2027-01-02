import 'dart:convert';
import 'package:http/http.dart' as http;

const _ua = {'User-Agent': 'GeoTrek/1.0 (app personale)'};

class GeoHit {
  final String name;
  final double lat, lon;
  const GeoHit(this.name, this.lat, this.lon);
  String get short => name.split(',').first.trim();
}

/// Cerca un luogo per nome (OpenStreetMap/Nominatim). Restituisce null se manca la rete.
Future<List<GeoHit>?> searchPlace(String text) async {
  try {
    final uri = Uri.parse('https://nominatim.openstreetmap.org/search?format=jsonv2&limit=6&accept-language=it&q=${Uri.encodeQueryComponent(text)}');
    final r = await http.get(uri, headers: _ua).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    return [
      for (final e in jsonDecode(r.body) as List)
        GeoHit(e['display_name'] as String, double.parse(e['lat'] as String), double.parse(e['lon'] as String)),
    ];
  } catch (_) {
    return null;
  }
}

/// Nome del luogo per delle coordinate, o null.
Future<String?> reverseName(double lat, double lon) async {
  try {
    final uri = Uri.parse('https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lon&zoom=14&accept-language=it');
    final r = await http.get(uri, headers: _ua).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    return (jsonDecode(r.body) as Map<String, dynamic>)['display_name'] as String?;
  } catch (_) {
    return null;
  }
}
