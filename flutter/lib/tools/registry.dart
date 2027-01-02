import '../screens/map_screen.dart';
import '../screens/route_screen.dart';
import '../screens/daylight_screen.dart';
import 'package:flutter/material.dart';
import '../core/capabilities.dart';
import 'units.dart';
import '../screens/astrology_screen.dart';
import '../screens/astrolabe_screen.dart';
import '../screens/sextant_screen.dart';
import '../screens/sundial_screen.dart';
import '../screens/places_screens.dart';
import '../screens/barometer_screens.dart';
import '../screens/motion_screens.dart';
import '../screens/gps_screens.dart';
import '../screens/coords_screen.dart';
import '../screens/emergency_screen.dart';
import '../screens/events_screen.dart';
import '../screens/stars_screen.dart';
import '../screens/planetarium_screen.dart';
import '../screens/sun_screen.dart';
import '../screens/moon_screen.dart';
import '../screens/planets_screen.dart';
import '../screens/almanac_screen.dart';
import '../screens/todo_screen.dart';

class Tool {
  final String id, title, hint;
  final String? short;
  final IconData icon;
  final Color? tint;
  final Need need;
  final Widget Function(BuildContext)? builder;
  const Tool(this.id, this.title, this.icon, {this.hint = '', this.short, this.tint, this.need = Need.none, this.builder});
  String get label => short ?? title;
}

enum RowKind { pair, featured, small }

class ToolRow {
  final RowKind kind;
  final List<Tool> tools; // featured: il primo è il grande, gli altri stanno a fianco
  const ToolRow(this.kind, this.tools);
}

class ToolGroup {
  final String title;
  final Color tint;
  final List<ToolRow> rows;
  const ToolGroup(this.title, this.tint, this.rows);
  List<Tool> get all => [for (final r in rows) ...r.tools];
}

Widget _todo(String t) => TodoScreen(title: t);

const _blue = Color.fromRGBO(92, 156, 214, 1);
const _green = Color.fromRGBO(107, 191, 138, 1);
const _violet = Color.fromRGBO(156, 138, 224, 1);
const _brass = Color.fromRGBO(201, 163, 74, 1);
const _signal = Color.fromRGBO(217, 66, 46, 1);

/// Stessi gruppi, righe e riquadri della scheda Strumenti di iOS.
final List<ToolGroup> toolGroups = [
  ToolGroup('Meteo e quota', _blue, [
    ToolRow(RowKind.pair, [
      Tool('baro', 'Barometro', Icons.speed, hint: 'Pressione e tendenza', builder: (c) => const BarometerScreen()),
      Tool('weather', 'Previsione dal barometro', Icons.thunderstorm, short: 'Previsione', hint: 'Tendenza del tempo', builder: (c) => const WeatherOutlookScreen()),
    ]),
  ]),
  ToolGroup('Posizione, movimento, sicurezza', _brass, [
    ToolRow(RowKind.featured, [
      Tool('find', 'Ritrova', Icons.explore, hint: 'Torna a un punto o ripercorri il tragitto', builder: (c) => const FindScreen()),
      Tool('coords', 'Formati di coordinate', Icons.place, short: 'Coordinate', hint: 'UTM, MGRS, Plus Code', builder: (c) => const CoordsScreen()),
      Tool('distance', 'Distanza', Icons.directions_walk, hint: 'Con GPS', need: Need.location, builder: (c) => const DistanceScreen()),
    ]),
    ToolRow(RowKind.pair, [
      Tool('map', 'Mappa', Icons.map, hint: 'Carte anche senza rete', builder: (c) => const MapScreen()),
      Tool('route', 'Rotta', Icons.navigation, hint: 'Segui una direzione', need: Need.magnetometer, builder: (c) => const RouteScreen()),
    ]),
    ToolRow(RowKind.small, [
      Tool('speed', 'Tachimetro', Icons.speed, need: Need.location, builder: (c) => const SpeedScreen()),
      Tool('sos', 'Emergenza', Icons.medical_services, short: 'SOS', tint: _signal, builder: (c) => const EmergencyScreen()),
      Tool('accel', 'Accelerometro e giroscopio', Icons.show_chart, short: 'Accel. e giro', need: Need.accelerometer, builder: (c) => const MotionScreen()),
    ]),
  ]),
  ToolGroup('Misure', _green, [
    ToolRow(RowKind.small, [
      Tool('level', 'Livella', Icons.straighten, need: Need.accelerometer, builder: (c) => const LevelScreen()),
      Tool('incl', 'Inclinometro', Icons.architecture, need: Need.accelerometer, builder: (c) => const InclinometerScreen()),
      Tool('measure', 'Metro', Icons.square_foot, need: Need.lidar),
      Tool('units', 'Convertitore', Icons.swap_horiz, builder: (c) => const UnitsScreen()),
    ]),
  ]),
  ToolGroup('Cielo', _violet, [
    ToolRow(RowKind.pair, [
      Tool('moon', 'Luna', Icons.nightlight_round, hint: 'Fasi, mappa e crateri', builder: (c) => const MoonScreen()),
      Tool('stars', 'Stelle e costellazioni', Icons.auto_awesome, short: 'Stelle', hint: '88 costellazioni, 247 stelle', builder: (c) => const StarsHubScreen()),
    ]),
    ToolRow(RowKind.pair, [
      Tool('tonight', 'Stasera nel cielo', Icons.nights_stay, short: 'Stasera', hint: 'Pianeti, Luna, ISS', builder: (c) => const TonightScreen()),
      Tool('events', 'Eclissi, congiunzioni e meteore', Icons.event, short: 'Eventi', hint: 'Calendario del cielo', builder: (c) => const EventsScreen()),
    ]),
    ToolRow(RowKind.pair, [
      Tool('sun', 'Sole', Icons.wb_sunny, hint: 'Alba, tramonto, crepuscoli', builder: (c) => const SunScreen()),
      Tool('daylight', 'Luce del giorno', Icons.wb_twilight, short: 'Luce', hint: 'Ora dorata e ora blu', builder: (c) => const DaylightScreen()),
    ]),
    ToolRow(RowKind.small, [
      Tool('planets', 'Pianeti', Icons.public, builder: (c) => const PlanetsScreen()),
      Tool('planetarium', 'Planetario', Icons.stars, builder: (c) => const PlanetariumScreen()),
      Tool('sextant', 'Sestante', Icons.my_location, need: Need.magnetometer, builder: (c) => const SextantScreen()),
    ]),
    ToolRow(RowKind.small, [
      Tool('sundial', 'Meridiana', Icons.wb_sunny_outlined, builder: (c) => const SundialScreen()),
      Tool('astrolabe', 'Astrolabio', Icons.blur_circular, builder: (c) => const AstrolabeScreen()),
      Tool('astro', 'Astrologia', Icons.grain, builder: (c) => const AstrologyScreen()),
      Tool('almanac', 'Almanacco', Icons.calendar_month, builder: (c) => const AlmanacScreen()),
    ]),
  ]),
];

Widget screenFor(BuildContext c, Tool t) => t.builder != null ? t.builder!(c) : _todo(t.title);
