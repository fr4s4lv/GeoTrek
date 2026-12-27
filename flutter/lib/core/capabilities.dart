import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Cosa offre il dispositivo. Gli strumenti che richiedono un sensore assente
/// restano visibili ma disattivati ("Non disponibile su questo dispositivo").
class Capabilities extends ChangeNotifier {
  bool accelerometer = false;
  bool gyroscope = false;
  bool magnetometer = false;
  bool barometer = false;
  bool gps = false;
  bool ready = false;

  bool get isDesktop =>
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  Future<bool> _probe<T>(Stream<T> Function() make) async {
    if (kIsWeb) return false;
    try {
      await make().first.timeout(const Duration(milliseconds: 1500));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> detect() async {
    final results = await Future.wait([
      _probe(() => accelerometerEventStream()),
      _probe(() => gyroscopeEventStream()),
      _probe(() => magnetometerEventStream()),
      _probe(() => barometerEventStream()),
      _gpsAvailable(),
    ]);
    accelerometer = results[0];
    gyroscope = results[1];
    magnetometer = results[2];
    barometer = results[3];
    gps = results[4];
    ready = true;
    notifyListeners();
  }

  Future<bool> _gpsAvailable() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  bool has(Need n) {
    switch (n) {
      case Need.none:
        return true;
      case Need.accelerometer:
        return accelerometer;
      case Need.gyroscope:
        return gyroscope;
      case Need.magnetometer:
        return magnetometer;
      case Need.barometer:
        return barometer;
      case Need.location:
        return gps;
      case Need.lidar:
        return false; // solo iPhone/iPad Pro con LiDAR (versione iOS)
    }
  }
}

enum Need { none, accelerometer, gyroscope, magnetometer, barometer, location, lidar }
