import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/capabilities.dart';
import 'core/location.dart';
import 'core/scope.dart';
import 'core/store.dart';
import 'screens/places_screens.dart';
import 'screens/settings_screen.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'core/theme.dart';
import 'screens/home_screen.dart';
import 'screens/tools_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GeoTrekApp());
}

class GeoTrekApp extends StatefulWidget {
  const GeoTrekApp({super.key});
  @override
  State<GeoTrekApp> createState() => _GeoTrekAppState();
}

class _GeoTrekAppState extends State<GeoTrekApp> {
  final caps = Capabilities();
  final place = Place();
  final store = Store();
  int tab = 0;

  @override
  void initState() {
    super.initState();
    place.load().then((_) => place.useDevice());
    caps.detect();
    store.load();
    keepAwakePref().then((v) => v ? WakelockPlus.enable() : null);
  }

  @override
  Widget build(BuildContext context) {
    const pages = <Widget>[
      HomeScreen(),
      TrackScreen(),
      ToolsScreen(),
      PlacesScreen(),
      HistoryScreen(),
    ];
    return AppScope(
      caps: caps,
      place: place,
      store: store,
      child: MaterialApp(
        title: 'GeoTrek',
        debugShowCheckedModeBanner: false,
        theme: GT.theme(),
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: IndexedStack(index: tab, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.explore), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.hiking), label: 'Percorso'),
              NavigationDestination(icon: Icon(Icons.build), label: 'Strumenti'),
              NavigationDestination(icon: Icon(Icons.place), label: 'Punti'),
              NavigationDestination(icon: Icon(Icons.history), label: 'Cronologia'),
            ],
          ),
        ),
      ),
    );
  }
}
