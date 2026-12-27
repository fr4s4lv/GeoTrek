import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/astro.dart';
import '../core/fmt.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';
import 'stars_extra.dart';
import 'art_cards.dart';

class StarInfo {
  final String id, name, designation, con, etymology, story;
  final List<String> variants;
  final double ra, dec, mag;
  StarInfo(Map<String, dynamic> j)
      : id = j['id'],
        name = j['name'],
        designation = j['designation'],
        con = j['con'],
        etymology = j['etymology'] ?? '',
        story = j['story'] ?? '',
        variants = [for (final v in j['variants'] as List) v.toString()],
        ra = (j['ra'] as num).toDouble(),
        dec = (j['dec'] as num).toDouble(),
        mag = (j['mag'] as num).toDouble();
}

class ConInfo {
  final String id, latin, italian, note;
  final double ra, dec;
  final Map<String, dynamic>? story;
  ConInfo(Map<String, dynamic> j)
      : id = j['id'],
        latin = j['latin'],
        italian = j['italian'],
        note = j['note'] ?? '',
        ra = (j['ra'] as num).toDouble(),
        dec = (j['dec'] as num).toDouble(),
        story = j['story'] as Map<String, dynamic>?;
}

class StarData {
  final List<StarInfo> stars;
  final List<ConInfo> cons;
  StarData(this.stars, this.cons);
  static StarData? _c;
  static Future<StarData> load() async {
    if (_c != null) return _c!;
    final s = jsonDecode(await rootBundle.loadString('assets/dati/stelle.json')) as Map<String, dynamic>;
    final c = jsonDecode(await rootBundle.loadString('assets/dati/costellazioni.json')) as Map<String, dynamic>;
    return _c = StarData(
      [for (final x in s['stars'] as List) StarInfo(x as Map<String, dynamic>)],
      [for (final x in c['constellations'] as List) ConInfo(x as Map<String, dynamic>)],
    );
  }
}

String raText(double deg) {
  final h = norm360(deg) / 15;
  var hh = h.floor();
  var mm = (h - hh) * 60;
  if (mm >= 59.95) {
    hh = (hh + 1) % 24;
    mm = 0;
  }
  return '${hh}h ${fnum(mm)}m';
}

String decText(double d) {
  final a = d.abs();
  var dd = a.floor();
  var mm = (a - dd) * 60;
  if (mm >= 59.95) {
    dd++;
    mm = 0;
  }
  return '${d < 0 ? '−' : '+'}$dd° ${fnum(mm)}′';
}

String norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[àáâä]'), 'a')
    .replaceAll(RegExp('[èéêë]'), 'e')
    .replaceAll(RegExp('[ìíîï]'), 'i')
    .replaceAll(RegExp('[òóôö]'), 'o')
    .replaceAll(RegExp('[ùúûü]'), 'u');

class StarsHubScreen extends StatelessWidget {
  const StarsHubScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Stelle e costellazioni'),
            bottom: const TabBar(isScrollable: true, tabs: [Tab(text: 'Stelle'), Tab(text: 'Costellazioni'), Tab(text: 'Catalogo IAU'), Tab(text: 'Antiche')]),
          ),
          body: Container(
            decoration: GT.background,
            child: FutureBuilder<StarData>(
              future: StarData.load(),
              builder: (c, s) => s.data == null
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(children: [_StarList(s.data!), _ConList(s.data!), IauListScreen(s.data!), const AncientListScreen()]),
            ),
          ),
        ),
      );
}

class _StarList extends StatefulWidget {
  final StarData d;
  const _StarList(this.d);
  @override
  State<_StarList> createState() => _StarListState();
}

class _StarListState extends State<_StarList> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final n = norm(q);
    final list = widget.d.stars
        .where((s) => n.isEmpty || norm(s.name).contains(n) || s.variants.any((v) => norm(v).contains(n)) || norm(s.designation).contains(n))
        .toList()
      ..sort((a, b) => a.mag.compareTo(b.mag));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: InputDecoration(hintText: 'Cerca fra ${widget.d.stars.length} stelle con nome', prefixIcon: const Icon(Icons.search)),
        ),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: list.length,
          itemBuilder: (c, i) {
            final s = list[i];
            return ListTile(
              title: Text(s.name),
              subtitle: Text('${s.designation} · mag ${fnum(s.mag, 2)}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StarDetail(s, widget.d))),
            );
          },
        ),
      ),
    ]);
  }
}

class StarDetail extends StatelessWidget {
  final StarInfo s;
  final StarData d;
  const StarDetail(this.s, this.d, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final jd = julianDate(DateTime.now());
    final e = starPosition(s.ra, s.dec, jd);
    final h = horizontal(e.ra, e.dec, jd, p.lat, p.lon);
    final con = d.cons.where((c) => c.id == s.con).cast<ConInfo?>().firstWhere((_) => true, orElse: () => null);
    return skyScaffold(s.name, [
      infoCard('Dati', [
        kv('Designazione', s.designation),
        kv('Costellazione', con?.italian ?? s.con),
        kv('Magnitudine', fnum(s.mag, 2)),
        kv('Ascensione retta (J2000)', raText(s.ra)),
        kv('Declinazione (J2000)', decText(s.dec)),
      ]),
      const SizedBox(height: 12),
      infoCard('Adesso a ${p.name}', [
        kv('Altezza', deg(h.alt)),
        kv('Azimut', '${deg(h.az)} ${cardinal(h.az)}'),
        kv('Visibilità', h.alt > 0 ? 'sopra l\'orizzonte' : 'sotto l\'orizzonte'),
      ]),
      if (s.variants.isNotEmpty) ...[const SizedBox(height: 12), infoCard('Altri nomi', [Text(s.variants.join(' · '))])],
      if (s.etymology.isNotEmpty) ...[
        const SizedBox(height: 12),
        infoCard('Etimologia', [Text(s.etymology, style: const TextStyle(height: 1.45))])
      ],
      if (s.story.isNotEmpty) ...[
        const SizedBox(height: 12),
        infoCard('Storia', [Text(s.story, style: const TextStyle(height: 1.45))])
      ],
    ]);
  }
}

class _ConList extends StatefulWidget {
  final StarData d;
  const _ConList(this.d);
  @override
  State<_ConList> createState() => _ConListState();
}

class _ConListState extends State<_ConList> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final n = norm(q);
    final list = widget.d.cons
        .where((c) => n.isEmpty || norm(c.italian).contains(n) || norm(c.latin).contains(n) || norm(c.id).contains(n))
        .toList()
      ..sort((a, b) => a.italian.compareTo(b.italian));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: const InputDecoration(hintText: 'Cerca fra le 88 costellazioni', prefixIcon: Icon(Icons.search)),
        ),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: list.length,
          itemBuilder: (c, i) => ListTile(
            title: Text(list[i].italian),
            subtitle: Text('${list[i].latin} · ${list[i].id}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ConDetail(list[i]))),
          ),
        ),
      ),
    ]);
  }
}

class ConDetail extends StatelessWidget {
  final ConInfo c;
  const ConDetail(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    final jd = julianDate(DateTime.now());
    final h = horizontal(c.ra, c.dec, jd, p.lat, p.lon);
    final st = c.story;
    return skyScaffold(c.italian, [
      infoCard('Dati', [
        kv('Nome latino', c.latin),
        kv('Sigla IAU', c.id),
        kv('Centro (AR / Dec)', '${raText(c.ra)} / ${decText(c.dec)}'),
        kv('Ora', h.alt > 0 ? 'sopra l\'orizzonte (${deg(h.alt, 0)} ${cardinal(h.az)})' : 'sotto l\'orizzonte'),
        if (st != null) kv('Origine', st['origin'] as String),
      ]),
      const SizedBox(height: 12),
      infoCard('In breve', [Text(c.note, style: const TextStyle(height: 1.45))]),
      if (st != null) ...[
        const SizedBox(height: 12),
        infoCard('Il mito e la storia', [Text(st['myth'] as String, style: const TextStyle(height: 1.45))]),
        const SizedBox(height: 12),
        infoCard('Nel cielo', [Text(st['visible'] as String, style: const TextStyle(height: 1.45))]),
      ],
      ConMapCard(c),
      ConArtCards(c),
      LongTexts(c.id),
      HistoricCards(id: c.id, name: c.italian),
    ]);
  }
}
