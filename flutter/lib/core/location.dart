import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Posizione dell'utente: GPS/rete se c'è, altrimenti l'ultima nota o quella inserita a mano.
class Place extends ChangeNotifier {
  double lat = 41.9028; // Roma, finché non arriva una posizione
  double lon = 12.4964;
  double alt = 0;
  double? accuracy;
  String name = 'Roma';
  bool manual = false;
  bool fixed = false;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    lat = p.getDouble('lat') ?? lat;
    lon = p.getDouble('lon') ?? lon;
    name = p.getString('placeName') ?? name;
    manual = p.getBool('placeManual') ?? false;
    notifyListeners();
  }

  Future<void> setManual(double la, double lo, String label) async {
    lat = la;
    lon = lo;
    name = label;
    alt = 0;
    accuracy = null;
    manual = true;
    fixed = true;
    await _save();
    notifyListeners();
  }

  Future<void> useDevice() async {
    manual = false;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 12));
      lat = pos.latitude;
      lon = pos.longitude;
      alt = pos.altitude;
      accuracy = pos.accuracy;
      name = 'Posizione attuale';
      fixed = true;
      await _save();
      notifyListeners();
    } catch (_) {
      // nessuna posizione: si resta sull'ultima nota
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('lat', lat);
    await p.setDouble('lon', lon);
    await p.setString('placeName', name);
    await p.setBool('placeManual', manual);
  }
}
