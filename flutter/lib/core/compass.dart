import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Bussola con compensazione dell'inclinazione (accelerometro + magnetometro), come Android.
/// `heading` è in gradi dal nord magnetico (0–360), nullo finché mancano i sensori.
class Compass extends ChangeNotifier {
  double? heading;
  double? pitch; // gradi: inclinazione del bordo superiore (positivo = verso l'alto)
  double? roll;
  double? cameraAzimuth; // direzione della fotocamera posteriore (asse -z)
  double? cameraElevation;
  bool available = false;
  StreamSubscription? _a, _m;
  List<double> _g = [0, 0, 9.8];
  double _smooth = 0;
  bool _has = false;

  void start() {
    _a ??= accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
      _g = [_g[0] + (e.x - _g[0]) * 0.2, _g[1] + (e.y - _g[1]) * 0.2, _g[2] + (e.z - _g[2]) * 0.2];
      pitch = m.atan2(_g[1], m.sqrt(_g[0] * _g[0] + _g[2] * _g[2])) * 180 / m.pi;
      roll = m.atan2(_g[0], m.sqrt(_g[1] * _g[1] + _g[2] * _g[2])) * 180 / m.pi;
    }, onError: (_) {});
    _m ??= magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
      final a = _g, mg = [e.x, e.y, e.z];
      // H = m × a (est), M = a × H (nord)
      final hx = mg[1] * a[2] - mg[2] * a[1];
      final hy = mg[2] * a[0] - mg[0] * a[2];
      final hz = mg[0] * a[1] - mg[1] * a[0];
      final norm = m.sqrt(hx * hx + hy * hy + hz * hz);
      if (norm < 0.1) return;
      final ny = a[2] * hx - a[0] * hz; // componente y di a × H
      final az = (m.atan2(hy, ny) * 180 / m.pi + 360) % 360;
      if (!_has) {
        _smooth = az;
        _has = true;
      } else {
        _smooth = (_smooth + ((az - _smooth + 540) % 360 - 180) * 0.15 + 360) % 360;
      }
      heading = _smooth;
      final gn = m.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
      if (gn > 1) {
        cameraElevation = m.asin((-a[2] / gn).clamp(-1.0, 1.0)) * 180 / m.pi;
        // vettori est (H) e nord (M = a × H) normalizzati; componente dell'asse -z
        final mx = a[1] * hz - a[2] * hy;
        final mn = m.sqrt(mx * mx + ny * ny + (a[0] * hy - a[1] * hx) * (a[0] * hy - a[1] * hx));
        final mz = a[0] * hy - a[1] * hx;
        if (mn > 0.01) {
          final east = -hz / norm;
          final north = -mz / mn;
          cameraAzimuth = (m.atan2(east, north) * 180 / m.pi + 360) % 360;
        }
      }
      available = true;
      notifyListeners();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _a?.cancel();
    _m?.cancel();
    super.dispose();
  }
}
