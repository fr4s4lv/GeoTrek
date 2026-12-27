import 'package:flutter/widgets.dart';
import 'capabilities.dart';
import 'location.dart';

/// Piccolo contenitore per Capabilities e Place, senza dipendenze esterne.
class AppScope extends InheritedWidget {
  final Capabilities caps;
  final Place place;
  const AppScope({super.key, required this.caps, required this.place, required super.child});

  static AppScope of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) => false;
}
