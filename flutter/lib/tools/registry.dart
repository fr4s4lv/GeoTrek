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
  final IconData icon;
  final Need need;
  final Widget Function(BuildContext)? builder;
  const Tool(this.id, this.title, this.icon,
      {this.hint = '', this.need = Need.none, this.builder});
}

class ToolGroup {
  final String title;
  final Color tint;
  final List<Tool> tools;
  const ToolGroup(this.title, this.tint, this.tools);
}

Widget _todo(String t) => TodoScreen(title: t);

/// Stessi gruppi della scheda Strumenti iOS. `builder` nullo = non ancora portato.
final List<ToolGroup> toolGroups = [
  ToolGroup('Altezza e tempo', const Color(0xFFC9A34A), [
    Tool('baro', 'Barometro', Icons.speed, hint: 'Sensore o dati da internet', builder: (c) => const BarometerScreen()),
    Tool('weather', 'Previsione dal barometro', Icons.thunderstorm, hint: 'Tendenza del tempo', builder: (c) => const WeatherOutlookScreen()),
  ]),
  ToolGroup('Orientamento', const Color(0xFF298580), [
    Tool('find', 'Ritrova', Icons.explore, hint: 'Torna a un punto salvato', builder: (c) => const FindScreen()),
    Tool('coords', 'Formati di coordinate', Icons.place, hint: 'UTM, MGRS, Plus Code', builder: (c) => const CoordsScreen()),
    Tool('distance', 'Distanza', Icons.directions_walk, hint: 'Con GPS', need: Need.location, builder: (c) => const DistanceScreen()),
  ]),
  ToolGroup('Movimento', const Color(0xFFB5703A), [
    Tool('speed', 'Tachimetro', Icons.speed, need: Need.location, builder: (c) => const SpeedScreen()),
    Tool('sos', 'Emergenza', Icons.medical_services, hint: 'Coordinate da comunicare', builder: (c) => const EmergencyScreen()),
    Tool('accel', 'Accelerometro e giroscopio', Icons.show_chart, need: Need.accelerometer, builder: (c) => const MotionScreen()),
  ]),
  ToolGroup('Misure', const Color(0xFF6B8E5A), [
    Tool('level', 'Livella', Icons.straighten, need: Need.accelerometer, builder: (c) => const LevelScreen()),
    Tool('incl', 'Inclinometro', Icons.architecture, need: Need.accelerometer, builder: (c) => const InclinometerScreen()),
    Tool('measure', 'Metro', Icons.square_foot, hint: 'Richiede LiDAR/AR (solo iPhone/iPad Pro)', need: Need.lidar),
    Tool('units', 'Convertitore', Icons.swap_horiz, builder: (c) => const UnitsScreen()),
  ]),
  ToolGroup('Cielo', const Color(0xFF4F6DB3), [
    Tool('moon', 'Luna', Icons.nightlight_round, hint: 'Fasi, orari, prossime fasi', builder: (c) => const MoonScreen()),
    Tool('stars', 'Stelle e costellazioni', Icons.auto_awesome, hint: '88 costellazioni, 247 stelle', builder: (c) => const StarsHubScreen()),
    Tool('tonight', 'Stasera nel cielo', Icons.nights_stay, hint: 'Pianeti e Luna', builder: (c) => const TonightScreen()),
    Tool('events', 'Eclissi, congiunzioni e meteore', Icons.event, hint: 'Calendario del cielo', builder: (c) => const EventsScreen()),
    Tool('iss', 'Stazione Spaziale', Icons.satellite_alt, hint: 'Passaggi sopra di te', builder: (c) => const IssScreen()),
    Tool('sun', 'Sole', Icons.wb_sunny, hint: 'Alba, tramonto, crepuscoli', builder: (c) => const SunScreen()),
    Tool('planets', 'Pianeti', Icons.public, hint: 'Posizioni, dati e storia', builder: (c) => const PlanetsScreen()),
    Tool('planetarium', 'Planetario', Icons.stars, hint: 'Stelle, costellazioni, Via Lattea', builder: (c) => const PlanetariumScreen()),
    Tool('sextant', 'Sestante', Icons.my_location, hint: 'Altezza degli astri', need: Need.magnetometer, builder: (c) => const SextantScreen()),
  ]),
  ToolGroup('Tradizione', const Color(0xFF8A5A8E), [
    Tool('sundial', 'Meridiana', Icons.wb_sunny_outlined, hint: 'Ombra e orientamento', builder: (c) => const SundialScreen()),
    Tool('astrolabe', 'Astrolabio', Icons.blur_circular, hint: 'Cielo, orizzonte e ore', builder: (c) => const AstrolabeScreen()),
    Tool('astro', 'Astrologia', Icons.grain, hint: 'Tema di nascita e cielo di adesso', builder: (c) => const AstrologyScreen()),
    Tool('almanac', 'Almanacco', Icons.calendar_month, hint: 'Santi, onomastici, Martirologio', builder: (c) => const AlmanacScreen()),
  ]),
];

Widget screenFor(BuildContext c, Tool t) => t.builder != null ? t.builder!(c) : _todo(t.title);
