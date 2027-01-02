import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/home_sensors.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import '../widgets/dials.dart';
import 'barometer_screens.dart';
import 'coords_screen.dart';
import 'moon_screen.dart';
import 'places_screens.dart';
import 'settings_screen.dart';
import 'sun_screen.dart';

String _dms(double v, String plus, String minus) {
  final a = v.abs();
  final d = a.floor();
  final mm = ((a - d) * 60).floor();
  final ss = ((a - d) * 60 - mm) * 60;
  return '$d° ${mm.toString().padLeft(2, '0')}′ ${ss.toStringAsFixed(1).padLeft(4, '0').replaceAll('.', ',')}″ ${v >= 0 ? plus : minus}';
}

String _latStr(double v, int f) => f == 1 ? _dms(v, 'N', 'S') : '${v.abs().toStringAsFixed(5).replaceAll('.', ',')}° ${v >= 0 ? 'N' : 'S'}';
String _lonStr(double v, int f) => f == 1 ? _dms(v, 'E', 'O') : '${v.abs().toStringAsFixed(5).replaceAll('.', ',')}° ${v >= 0 ? 'E' : 'O'}';
const _cards = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
String _cardinal(double h) => _cards[((h % 360 + 22.5) ~/ 45) % 8];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeSensors? hs;
  CompassStyle cStyle = CompassStyle.classic;
  AltimeterStyle aStyle = AltimeterStyle.classic;
  int coordFormat = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        cStyle = CompassStyle.values[(p.getInt('compassStyle') ?? 0).clamp(0, CompassStyle.values.length - 1)];
        aStyle = AltimeterStyle.values[(p.getInt('altimeterStyle') ?? 0).clamp(0, AltimeterStyle.values.length - 1)];
        coordFormat = p.getInt('coordFormat') ?? 0;
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (hs == null) {
      final s = AppScope.of(context);
      hs = HomeSensors(s.caps, s.place)..init();
      s.place.startLive();
    }
  }

  @override
  void dispose() {
    hs?.dispose();
    super.dispose();
  }

  Future<void> _save(String k, int v) async => (await SharedPreferences.getInstance()).setInt(k, v);

  void _toast(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t), duration: const Duration(milliseconds: 1800)));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final h = hs!;
    return ListenableBuilder(
      listenable: Listenable.merge([s.caps, s.place, h]),
      builder: (context, _) {
        final p = s.place;
        return Scaffold(
          appBar: AppBar(title: const Text('GeoTrek'), actions: [
            IconButton(
              tooltip: 'Impostazioni',
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ]),
          body: Container(
            decoration: GT.background,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  _placeCard(p, h),
                  const SizedBox(height: 16),
                  _instruments(h),
                  const SizedBox(height: 6),
                  const Center(child: Text('Tocca per ingrandire · tieni premuto per cambiare modello', style: TextStyle(fontSize: 10, color: Colors.white54))),
                  const SizedBox(height: 6),
                  _altControls(h, p),
                  const SizedBox(height: 16),
                  _coordinates(p),
                  const SizedBox(height: 16),
                  _shortcuts(),
                  const SizedBox(height: 16),
                  _actions(p),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tinted(Widget child, Color tint, double strength) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tint.withOpacity(strength), tint.withOpacity(0.05)]),
          border: Border.all(color: tint.withOpacity(0.3)),
        ),
        child: child,
      );

  // ------------------------------------------------------------ luogo
  Widget _placeCard(dynamic p, HomeSensors h) {
    final i = h.info;
    final lines = <Widget>[];
    if (p.manual) {
      lines.add(Text(p.name as String, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600, fontFamily: 'serif')));
      lines.add(const Text('Posizione inserita a mano', style: TextStyle(color: Colors.white60, fontSize: 12)));
    }
    if (i != null) {
      if (!p.manual) lines.add(Text(i.locality ?? i.subLocality ?? i.nearby ?? 'Località senza nome', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600, fontFamily: 'serif')));
      if (i.subLocality != null && i.subLocality != i.locality) lines.add(Text(i.subLocality!));
      if (i.nearby != null && i.nearby != i.locality && i.nearby != i.subLocality) lines.add(Text('Zona: ${i.nearby}'));
      if (i.province != null && i.province != i.locality) lines.add(Text('Provincia di ${i.province}', style: const TextStyle(fontSize: 13, color: Colors.white60)));
      final line = [i.region, i.country].whereType<String>().join(', ');
      if (line.isNotEmpty) lines.add(Text(line, style: const TextStyle(fontSize: 13, color: Colors.white60)));
      final detail = [i.street, i.postalCode == null ? null : 'CAP ${i.postalCode}'].whereType<String>().join(', ');
      if (detail.isNotEmpty) lines.add(Text(detail, style: const TextStyle(fontSize: 12, color: Colors.white60)));
      if (h.infoStale) lines.add(const Text('Ultimo luogo noto: in attesa di aggiornare', style: TextStyle(fontSize: 11, color: Colors.white54)));
    } else if (!p.manual) {
      lines.add(Text(h.infoFailed ? 'Non riesco a ricavare il nome del luogo. Serve la connessione a Internet.' : 'Cerco il luogo…', style: const TextStyle(color: Colors.white60)));
    }
    return _tinted(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Dove sei?', style: TextStyle(color: GT.brass, fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 4),
        ...lines,
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 0, children: [
          TextButton.icon(onPressed: p.useDevice, icon: const Icon(Icons.my_location, size: 16), label: const Text('Posizione del dispositivo')),
          TextButton.icon(onPressed: () => _editManual(context, p), icon: const Icon(Icons.edit_location_alt, size: 16), label: const Text('Inserisci a mano')),
        ]),
      ]),
      GT.teal,
      0.30,
    );
  }

  // ------------------------------------------------------- bussola e altimetro
  Widget _instruments(HomeSensors h) {
    final alt = h.bestAltitude;
    Widget card({required Widget dial, required String label, required String value, required String note, required Color noteColor, required VoidCallback tap, required VoidCallback long}) => Expanded(
          child: GestureDetector(
            onTap: tap,
            onLongPress: () {
              HapticFeedback.mediumImpact();
              long();
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white10)),
              child: Column(children: [
                AspectRatio(aspectRatio: 1, child: dial),
                const SizedBox(height: 8),
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]))),
                SizedBox(height: 30, child: Center(child: Text(note, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: noteColor)))),
              ]),
            ),
          ),
        );
    final compassOk = hs!.caps.accelerometer && hs!.caps.magnetometer;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        card(
          dial: CustomPaint(painter: CompassPainter(cStyle, h.headingUnwrapped)),
          label: 'Direzione',
          value: h.hasHeading ? '${h.heading.round() % 360}° ${_cardinal(h.heading)}' : '–',
          note: !h.caps.ready ? '' : (compassOk ? (h.hasHeading ? (h.trueNorth ? 'Nord geografico' : 'Nord magnetico') : 'Cerco la direzione…') : 'Sensore non disponibile'),
          noteColor: compassOk ? Colors.white54 : GT.signal,
          tap: () => _fullCompass(h),
          long: _pickCompass,
        ),
        const SizedBox(width: 12),
        card(
          dial: CustomPaint(painter: AltimeterPainter(aStyle, alt ?? 0)),
          label: 'Altitudine',
          value: '${alt == null ? '–' : alt.round().toString()} m',
          note: h.altitudeSource,
          noteColor: GT.brass,
          tap: () => _fullAltimeter(h),
          long: _pickAltimeter,
        ),
      ]),
    );
  }

  Widget _altControls(HomeSensors h, dynamic p) {
    final baro = h.caps.barometer;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Misura la quota con', style: TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 0, label: const Text('Barometro'), enabled: baro),
              const ButtonSegment(value: 1, label: Text('GPS')),
              const ButtonSegment(value: 2, label: Text('Internet')),
            ],
            selected: {h.preferredAltitude},
            onSelectionChanged: (v) => h.setAltSource(v.first),
          ),
        ),
        if (h.caps.ready && !baro)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Barometro: sensore non disponibile su questo dispositivo. Uso GPS o internet.', style: TextStyle(fontSize: 11, color: GT.signal)),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 18, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (h.gpsAltitude != null) _stat('GPS', '${h.gpsAltitude!.round()} m${p.accuracy == null ? '' : ' (±${p.accuracy!.round()})'}'),
          if (h.internetAlt != null) _stat('Internet', '${h.internetAlt!.round()} m'),
          if (h.pressure != null) _stat('Pressione', '${h.pressure!.toStringAsFixed(1).replaceAll('.', ',')} hPa'),
          if (h.baroOffset != null) TextButton(onPressed: h.recalibrate, child: const Text('Ricalibra col GPS')),
        ]),
      ]),
    );
  }

  Widget _stat(String t, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        Text(v, style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()])),
      ]);

  // ---------------------------------------------------------- coordinate
  Widget _coordinates(dynamic p) => _tinted(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('Coordinate', style: TextStyle(fontSize: 13, color: Colors.white60)),
            const Spacer(),
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [ButtonSegment(value: 0, label: Text('Decimali')), ButtonSegment(value: 1, label: Text('Gradi'))],
              selected: {coordFormat},
              onSelectionChanged: (v) {
                setState(() => coordFormat = v.first);
                _save('coordFormat', v.first);
              },
            ),
          ]),
          const SizedBox(height: 8),
          Text(_latStr(p.lat as double, coordFormat), style: const TextStyle(fontSize: 20, fontFamily: 'monospace', fontWeight: FontWeight.w500)),
          Text(_lonStr(p.lon as double, coordFormat), style: const TextStyle(fontSize: 20, fontFamily: 'monospace', fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(p.accuracy != null && !p.manual ? 'Precisione ±${(p.accuracy as double).round()} m' : (p.manual ? 'Posizione a mano' : 'In attesa del segnale GPS…'), style: const TextStyle(fontSize: 12, color: Colors.white60))),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoordsScreen())),
              icon: const Icon(Icons.grid_view, size: 15),
              label: const Text('Altri formati', style: TextStyle(fontSize: 12)),
            ),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '${(p.lat as double).toStringAsFixed(6)}, ${(p.lon as double).toStringAsFixed(6)}'));
                _toast('Coordinate copiate');
              },
              icon: const Icon(Icons.copy, size: 15),
              label: const Text('Copia', style: TextStyle(fontSize: 12)),
            ),
          ]),
        ]),
        GT.teal,
        0.20,
      );

  // ----------------------------------------------------------- scorciatoie e azioni
  Widget _shortcuts() {
    Widget sc(String t, IconData i, WidgetBuilder b) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: b)),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
              child: Column(children: [
                Icon(i, color: GT.brass),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: const TextStyle(fontSize: 12))),
              ]),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.only(left: 4, bottom: 6), child: Text('Scorciatoie', style: TextStyle(fontSize: 13, color: Colors.white60))),
      Row(children: [
        sc('Barometro', Icons.speed, (_) => const BarometerScreen()),
        const SizedBox(width: 10),
        sc('Luna', Icons.nightlight_round, (_) => const MoonScreen()),
        const SizedBox(width: 10),
        sc('Sole', Icons.wb_sunny, (_) => const SunScreen()),
        const SizedBox(width: 10),
        sc('Ritrova', Icons.explore, (_) => const FindScreen()),
      ]),
    ]);
  }

  Widget _actions(dynamic p) => Column(children: [
        Row(children: [
          Expanded(
            child: FilledButton.icon(onPressed: () => savePlaceDialog(context), icon: const Icon(Icons.add_location_alt), label: const Text('Salva posizione')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(onPressed: () => recordLog(context), icon: const Icon(Icons.history), label: const Text('Registra')),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FindScreen())),
            icon: const Icon(Icons.explore),
            label: const Text('Ritrova una posizione'),
          ),
        ),
      ]);

  // ------------------------------------------------------------ finestre
  void _pickCompass() {
    final h = hs!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: GT.ink,
      builder: (c) => SafeArea(
        child: ListenableBuilder(
          listenable: h,
          builder: (c, _) => Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              title: const Text('Nord geografico (invece del magnetico)'),
              subtitle: Text('Declinazione qui: ${h.declination >= 0 ? '+' : '−'}${h.declination.abs().toStringAsFixed(1).replaceAll('.', ',')}°', style: const TextStyle(fontSize: 12)),
              value: h.trueNorth,
              onChanged: h.setTrueNorth,
            ),
            Flexible(
              child: GridView.count(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            crossAxisCount: 2,
            mainAxisSpacing: 20,
            crossAxisSpacing: 16,
            childAspectRatio: 0.78,
            children: [
              for (final st in CompassStyle.values)
                GestureDetector(
                  onTap: () {
                    setState(() => cStyle = st);
                    _save('compassStyle', st.index);
                    Navigator.pop(c);
                  },
                  child: Column(children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cStyle == st ? GT.brass : Colors.transparent, width: 3)),
                        child: CustomPaint(size: Size.infinite, painter: CompassPainter(st, h.headingUnwrapped)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(st.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(st.subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white60)),
                  ]),
                ),
            ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _pickAltimeter() {
    final h = hs!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: GT.ink,
      builder: (c) => SafeArea(
        child: GridView.count(
          padding: const EdgeInsets.all(16),
          crossAxisCount: 2,
          mainAxisSpacing: 20,
          crossAxisSpacing: 16,
          childAspectRatio: 0.78,
          children: [
            for (final st in AltimeterStyle.values)
              GestureDetector(
                onTap: () {
                  setState(() => aStyle = st);
                  _save('altimeterStyle', st.index);
                  Navigator.pop(c);
                },
                child: Column(children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: aStyle == st ? GT.brass : Colors.transparent, width: 3)),
                      child: CustomPaint(size: Size.infinite, painter: AltimeterPainter(st, h.bestAltitude ?? 0)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(st.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(st.subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white60)),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  void _fullCompass(HomeSensors h) => Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ListenableBuilder(
          listenable: h,
          builder: (c, _) => Scaffold(
            appBar: AppBar(title: const Text('Bussola')),
            body: Container(
              decoration: GT.background,
              padding: const EdgeInsets.all(20),
              child: GestureDetector(
                onLongPress: _pickCompass,
                child: Column(children: [
                  Expanded(child: Center(child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: CompassPainter(cStyle, h.headingUnwrapped))))),
                  Text(h.hasHeading ? '${h.heading.round() % 360}° ${_cardinal(h.heading)}' : '–', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w600)),
                  Text(h.caps.accelerometer && h.caps.magnetometer ? (h.trueNorth ? 'Nord geografico' : 'Nord magnetico') : 'Sensore non disponibile', style: const TextStyle(color: Colors.white60)),
                  const SizedBox(height: 12),
                  const Text('Tieni premuto lo strumento per cambiare modello', style: TextStyle(fontSize: 11, color: Colors.white54)),
                ]),
              ),
            ),
          ),
        ),
      ));

  void _fullAltimeter(HomeSensors h) => Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ListenableBuilder(
          listenable: h,
          builder: (c, _) => Scaffold(
            appBar: AppBar(title: const Text('Altimetro')),
            body: Container(
              decoration: GT.background,
              padding: const EdgeInsets.all(20),
              child: GestureDetector(
                onLongPress: _pickAltimeter,
                child: Column(children: [
                  Expanded(child: Center(child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: AltimeterPainter(aStyle, h.bestAltitude ?? 0))))),
                  Text('${h.bestAltitude?.round() ?? '–'} m', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w600)),
                  Text(h.altitudeSource, style: const TextStyle(color: GT.brass)),
                  const SizedBox(height: 12),
                  const Text('Tieni premuto lo strumento per cambiare modello', style: TextStyle(fontSize: 11, color: Colors.white54)),
                ]),
              ),
            ),
          ),
        ),
      ));

  Future<void> _editManual(BuildContext context, dynamic p) async {
    final la = TextEditingController(text: (p.lat as double).toStringAsFixed(5));
    final lo = TextEditingController(text: (p.lon as double).toStringAsFixed(5));
    final nm = TextEditingController(text: p.manual ? p.name as String : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Posizione a mano'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nm, decoration: const InputDecoration(labelText: 'Nome del luogo')),
          TextField(controller: la, decoration: const InputDecoration(labelText: 'Latitudine (es. 41,9028)'), keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true)),
          TextField(controller: lo, decoration: const InputDecoration(labelText: 'Longitudine (es. 12,4964)'), keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salva')),
        ],
      ),
    );
    if (ok != true) return;
    final a = double.tryParse(la.text.replaceAll(',', '.'));
    final b = double.tryParse(lo.text.replaceAll(',', '.'));
    if (a == null || b == null || a.abs() > 90 || b.abs() > 180) return;
    await p.setManual(a, b, nm.text.trim().isEmpty ? 'Posizione scelta' : nm.text.trim());
  }
}
