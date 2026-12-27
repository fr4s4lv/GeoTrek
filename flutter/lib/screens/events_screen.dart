import 'package:flutter/material.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/moon.dart';
import '../core/planets.dart';
import '../core/satellite.dart';
import '../core/scope.dart';
import '../core/sky_events.dart';
import '../core/theme.dart';
import 'almanac_screen.dart' show dateLabel;
import 'sky_common.dart';

const _mesi = ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'];
String shortDate(DateTime d) => '${d.day} ${_mesi[d.month - 1]} ${d.year}';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Eclissi, congiunzioni e meteore'),
          bottom: const TabBar(tabs: [Tab(text: 'Eclissi'), Tab(text: 'Congiunzioni'), Tab(text: 'Meteore')]),
        ),
        body: Container(
          decoration: GT.background,
          child: TabBarView(children: [
            _Eclipses(p.lat, p.lon),
            const _Conjunctions(),
            _Meteors(),
          ]),
        ),
      ),
    );
  }
}

class _Eclipses extends StatelessWidget {
  final double lat, lon;
  const _Eclipses(this.lat, this.lon);
  @override
  Widget build(BuildContext context) {
    final list = upcomingEclipses(DateTime.now(), lat, lon);
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final e in list)
        Card(
          child: ListTile(
            leading: Icon(e.solar ? Icons.wb_sunny : Icons.nightlight_round, color: GT.brass),
            title: Text(e.title),
            subtitle: Text('${shortDate(e.date)}, ${hm(e.date)}'
                '${e.visibleHere == null ? '' : (e.visibleHere! ? ' · la Luna è sopra l\'orizzonte' : ' · non visibile da qui')}'),
          ),
        ),
      const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'Le date sono quelle dell\'allineamento (il massimo cade entro poche decine di minuti). Il tipo è una stima, con margine di errore nei casi al limite. Le eclissi di Sole non indicano la visibilità dal tuo luogo.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ),
    ]);
  }
}

class _Conjunctions extends StatelessWidget {
  const _Conjunctions();
  @override
  Widget build(BuildContext context) {
    final list = upcomingConjunctions(DateTime.now());
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final c in list)
        Card(
          child: ListTile(
            leading: const Icon(Icons.join_inner, color: GT.brass),
            title: Text('${c.a} e ${c.b}'),
            subtitle: Text('${shortDate(c.date)}, ${hm(c.date)} · distanza ${deg(c.separation)} · ${c.note}'),
          ),
        ),
      if (list.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Nessun avvicinamento stretto nei prossimi mesi.')),
    ]);
  }
}

class _Meteors extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final list = [...meteorShowers]..sort((a, b) => a.nextPeak(now).compareTo(b.nextPeak(now)));
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final s in list)
        Builder(builder: (context) {
          final peak = s.nextPeak(now);
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(s.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
                  Text('${s.zhr}/ora', style: const TextStyle(color: GT.brass)),
                ]),
                Text('Massimo: ${shortDate(peak)} · ${moonNote(moonLight(peak))}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                const SizedBox(height: 6),
                Text('${s.note} Origine: ${s.parent}.', style: const TextStyle(height: 1.35)),
              ]),
            ),
          );
        }),
    ]);
  }
}

/// «Stasera nel cielo»: riepilogo della serata.
class TonightScreen extends StatelessWidget {
  const TonightScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final now = DateTime.now();
    final sun = riseSet(sunEq, now, p.lat, p.lon, sunThreshold);
    final evening = sun.set == null ? DateTime(now.year, now.month, now.day, 21) : sun.set!.add(const Duration(hours: 1, minutes: 15));
    final jd = julianDate(evening);
    final ms = moonState(evening);
    final mh = horizontal(moonEq(jd).ra, moonEq(jd).dec, jd, p.lat, p.lon);

    final rows = <Widget>[];
    for (final pl in observablePlanets) {
      if (pl == Planet.uranus || pl == Planet.neptune || pl == Planet.pluto) continue;
      final pos = planetPosition(pl, jd);
      final h = horizontal(pos.ra, pos.dec, jd, p.lat, p.lon);
      rows.add(kv(pl.italian,
          h.alt > 5 ? '${deg(h.alt, 0)} verso ${cardinal(h.az)} · mag ${fnum(pos.magnitude)}' : (h.alt > -2 ? 'bassa sull\'orizzonte' : 'non visibile')));
    }
    final next = ([...meteorShowers]..sort((a, b) => a.nextPeak(now).compareTo(b.nextPeak(now)))).first;
    final ecl = upcomingEclipses(now, p.lat, p.lon, years: 3);
    return skyScaffold('Stasera nel cielo', [
      infoCard('${dateLabel(now)} a ${p.name}', [
        kv('Tramonto del Sole', hm(sun.set)),
        kv('Riferimento: ore', hm(evening)),
        kv('Luna', '${ms.name}, ${fnum(ms.illumination * 100, 0)} %'),
        kv('Altezza della Luna', mh.alt > 0 ? '${deg(mh.alt, 0)} verso ${cardinal(mh.az)}' : 'sotto l\'orizzonte'),
      ]),
      const SizedBox(height: 12),
      infoCard('Pianeti visibili', rows),
      const SizedBox(height: 12),
      infoCard('Prossimo sciame meteorico', [
        kv(next.name, shortDate(next.nextPeak(now))),
        Text(moonNote(moonLight(next.nextPeak(now))), style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
      if (ecl.isNotEmpty) ...[
        const SizedBox(height: 12),
        infoCard('Prossima eclissi', [kv(ecl.first.title, shortDate(ecl.first.date))]),
      ],
    ]);
  }
}

/// Passaggi della Stazione Spaziale Internazionale sopra il luogo.
class IssScreen extends StatefulWidget {
  const IssScreen({super.key});
  @override
  State<IssScreen> createState() => _IssScreenState();
}

class _IssScreenState extends State<IssScreen> {
  Tle? tle;
  bool done = false;
  List<SatPass> passes = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = AppScope.of(context).place;
      final t = await fetchIss();
      final ps = t == null ? <SatPass>[] : issPasses(t, DateTime.now(), p.lat, p.lon);
      if (mounted) {
        setState(() {
          tle = t;
          passes = ps;
          done = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    if (!done) return skyScaffold('Stazione Spaziale', [const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))]);
    if (tle == null) {
      return skyScaffold('Stazione Spaziale', [const Padding(padding: EdgeInsets.all(16), child: Text('Elementi orbitali non disponibili: serve una connessione a internet (CelesTrak).'))]);
    }
    return skyScaffold('Stazione Spaziale', [
      infoCard('Passaggi sopra ${p.name}', [
        if (passes.isEmpty) const Text('Nessun passaggio alto nei prossimi giorni.'),
        for (final x in passes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${shortDate(x.rise)}  ${hm(x.rise)} → ${hm(x.set)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('altezza massima ${deg(x.maxElevation, 0)} · da ${cardinal(x.riseAz)} a ${cardinal(x.setAz)} · ${x.visible ? 'visibile a occhio nudo' : 'non visibile (di giorno o in ombra)'}',
                  style: TextStyle(fontSize: 12, color: x.visible ? GT.brass : Colors.white54)),
            ]),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.all(8),
        child: Text('Elementi orbitali del ${shortDate(tle!.fetched)} (CelesTrak). Precisione di qualche decina di secondi nel primo giorno, poi peggiora.',
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ),
    ]);
  }
}
