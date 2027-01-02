import 'dart:async';
import 'dart:convert';
import 'dart:math' as m;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'capabilities.dart';
import 'compass.dart';
import 'declination.dart';
import 'location.dart';

class PlaceInfo {
  final String? locality, subLocality, nearby, province, region, country, street, postalCode;
  const PlaceInfo({this.locality, this.subLocality, this.nearby, this.province, this.region, this.country, this.street, this.postalCode});
}

/// Strumenti della Home: bussola, barometro, quota (barometro, GPS o internet) e nome del luogo.
class HomeSensors extends ChangeNotifier {
  final Capabilities caps;
  final Place place;
  HomeSensors(this.caps, this.place);

  final compass = Compass();
  double headingUnwrapped = 0;
  double _lastHeading = 0;
  bool hasHeading = false;

  bool trueNorth = false;
  double declination = 0;
  double? pressure; // hPa
  double? baroOffset;
  double? internetAlt;
  int preferredAltitude = 0; // 0 barometro, 1 GPS, 2 internet
  PlaceInfo? info;
  bool infoFailed = false, infoStale = false;
  String? _infoKey, _altKey;
  StreamSubscription? _b;
  bool _started = false, disposed = false;

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    preferredAltitude = p.getInt('altSource') ?? (caps.barometer ? 0 : 1);
    trueNorth = p.getBool('trueNorth') ?? false;
    caps.addListener(_start);
    place.addListener(_onPlace);
    _start();
    _onPlace();
  }

  void _start() {
    if (_started || !caps.ready) return;
    _started = true;
    if (caps.accelerometer && caps.magnetometer) {
      compass.addListener(_onCompass);
      compass.start();
    }
    if (caps.barometer) {
      _b = barometerEventStream(samplingPeriod: SensorInterval.normalInterval).listen((e) {
        pressure = e.pressure;
        _calibrate(false);
        notifyListeners();
      }, onError: (_) {});
    }
    if (!caps.barometer && preferredAltitude == 0) preferredAltitude = 1;
    notifyListeners();
  }

  void _onCompass() {
    final raw = compass.heading;
    if (raw == null) return;
    final h = trueNorth ? (raw + declination + 360) % 360 : raw;
    if (!hasHeading) {
      headingUnwrapped = h;
    } else {
      final d = ((h - _lastHeading + 540) % 360) - 180;
      headingUnwrapped += d;
    }
    _lastHeading = h;
    hasHeading = true;
    notifyListeners();
  }

  double get heading => ((headingUnwrapped % 360) + 360) % 360;

  // ---- quota
  static double _stdAlt(double hpa) => 44330.0 * (1 - m.pow(hpa / 1013.25, 0.190263).toDouble());

  double? get gpsAltitude => place.fixed && !place.manual && place.accuracy != null ? place.alt : null;

  void _calibrate(bool force) {
    final g = gpsAltitude;
    if (pressure == null || g == null) return;
    if (baroOffset == null || force) baroOffset = g - _stdAlt(pressure!);
  }

  void recalibrate() {
    baroOffset = null;
    _calibrate(true);
    notifyListeners();
  }

  double? get baroAltitude => (baroOffset != null && pressure != null) ? baroOffset! + _stdAlt(pressure!) : null;

  double? get bestAltitude {
    switch (preferredAltitude) {
      case 0:
        return baroAltitude ?? gpsAltitude ?? internetAlt;
      case 2:
        return internetAlt ?? gpsAltitude;
      default:
        return gpsAltitude ?? internetAlt;
    }
  }

  String get altitudeSource {
    switch (preferredAltitude) {
      case 0:
        if (baroAltitude != null) return 'Barometro, tarato sul GPS';
        if (gpsAltitude != null) return 'GPS (il barometro si sta tarando)';
        if (internetAlt != null) return 'Internet (rilievo del terreno)';
      case 2:
        if (internetAlt != null) return 'Internet (rilievo del terreno)';
        if (gpsAltitude != null) return 'GPS (in attesa di internet)';
      default:
        if (gpsAltitude != null) return 'GPS';
        if (internetAlt != null) return 'Internet (il GPS non ha la quota)';
    }
    return 'In attesa del segnale…';
  }

  Future<void> setAltSource(int v) async {
    preferredAltitude = v;
    (await SharedPreferences.getInstance()).setInt('altSource', v);
    notifyListeners();
  }

  // ---- luogo e quota da internet
  void _updateDecl() {
    try {
      declination = Declination.at(place.lat, place.lon, altKm: (place.alt.isFinite ? place.alt : 0) / 1000);
    } catch (_) {}
  }

  Future<void> setTrueNorth(bool v) async {
    trueNorth = v;
    hasHeading = false;
    (await SharedPreferences.getInstance()).setBool('trueNorth', v);
    notifyListeners();
  }

  void _onPlace() {
    _updateDecl();
    _calibrate(false);
    _fetchInfo();
    _fetchElevation();
    notifyListeners();
  }

  Future<void> _fetchElevation() async {
    final k = '${place.lat.toStringAsFixed(3)},${place.lon.toStringAsFixed(3)}';
    if (k == _altKey) return;
    _altKey = k;
    try {
      final r = await http.get(Uri.parse('https://api.open-meteo.com/v1/elevation?latitude=${place.lat}&longitude=${place.lon}')).timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        final e = (j['elevation'] as List?)?.first;
        if (e is num) {
          internetAlt = e.toDouble();
          if (!disposed) notifyListeners();
        }
      }
    } catch (_) {
      _altKey = null;
    }
  }

  Future<void> _fetchInfo() async {
    final k = '${place.lat.toStringAsFixed(3)},${place.lon.toStringAsFixed(3)}';
    if (k == _infoKey) return;
    _infoKey = k;
    try {
      final uri = Uri.parse('https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${place.lat}&lon=${place.lon}&zoom=18&addressdetails=1&accept-language=it');
      final r = await http.get(uri, headers: {'User-Agent': 'GeoTrek/1.0 (app personale)'}).timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final a = (jsonDecode(r.body) as Map<String, dynamic>)['address'] as Map<String, dynamic>?;
        if (a != null) {
          String? s(List<String> keys) {
            for (final k in keys) {
              final v = a[k];
              if (v is String && v.isNotEmpty) return v;
            }
            return null;
          }

          final street = s(['road', 'pedestrian', 'footway', 'path']);
          final hn = s(["house_number"]);
          info = PlaceInfo(
            locality: s(['city', 'town', 'village', 'municipality']),
            subLocality: s(['suburb', 'neighbourhood', 'quarter', 'city_district', 'hamlet']),
            nearby: s(['hamlet', 'isolated_dwelling', 'locality', 'natural', 'leisure']),
            province: s(['county', 'state_district']),
            region: s(['state', 'region']),
            country: s(['country']),
            street: street == null ? null : (hn == null ? street : "$street, $hn"),
            postalCode: s(['postcode']),
          );
          infoFailed = false;
          infoStale = false;
          if (!disposed) notifyListeners();
          return;
        }
      }
      throw Exception('no');
    } catch (_) {
      _infoKey = null;
      if (info == null) {
        infoFailed = true;
      } else {
        infoStale = true;
      }
      if (!disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    disposed = true;
    caps.removeListener(_start);
    place.removeListener(_onPlace);
    _b?.cancel();
    compass.removeListener(_onCompass);
    compass.dispose();
    super.dispose();
  }
}
