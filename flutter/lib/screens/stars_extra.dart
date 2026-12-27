import 'dart:convert';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../core/astro.dart';
import '../core/theme.dart';
import 'sky_common.dart';
import 'stars_screen.dart';
import 'art_cards.dart';

// ---------------------------------------------------------------- Catalogo IAU

class IauName {
  final String name, designation, conLatin, origin, exoYear, starId, note;
  IauName(List<String> f)
      : name = f[0],
        designation = f[1],
        conLatin = f[2],
        origin = f[3],
        exoYear = f[4],
        starId = f[5],
        note = f[6];
  bool get isExo => exoYear.isNotEmpty;
}

Future<List<IauName>> _loadIau() async {
  final t = await rootBundle.loadString('assets/dati/iau_nomi.txt');
  final out = <IauName>[];
  for (final line in const LineSplitter().convert(t)) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('|');
    if (parts.length < 7) continue;
    out.add(IauName([...parts.sublist(0, 6), parts.sublist(6).join('|')]));
  }
  return out;
}

String _conIt(StarData d, String latin) {
  final k = norm(latin).replaceAll(RegExp('[^a-z0-9]'), '');
  for (final c in d.cons) {
    if (norm(c.latin).replaceAll(RegExp('[^a-z0-9]'), '') == k) return c.italian;
  }
  return latin;
}

class IauListScreen extends StatefulWidget {
  final StarData d;
  const IauListScreen(this.d, {super.key});
  @override
  State<IauListScreen> createState() => _IauListScreenState();
}

class _IauListScreenState extends State<IauListScreen> {
  List<IauName> all = [];
  String q = '', origin = '';
  int scope = 0, sort = 0;

  @override
  void initState() {
    super.initState();
    _loadIau().then((l) => mounted ? setState(() => all = l) : null);
  }

  @override
  Widget build(BuildContext context) {
    final n = norm(q.trim());
    var list = all.where((e) {
      if (scope == 1 && e.isExo) return false;
      if (scope == 2 && !e.isExo) return false;
      if (origin.isNotEmpty && e.origin != origin) return false;
      if (n.isEmpty) return true;
      return norm(e.name).contains(n) || norm(e.designation).contains(n) || norm(_conIt(widget.d, e.conLatin)).contains(n) || norm(e.conLatin).contains(n) || norm(e.origin).contains(n) || norm(e.note).contains(n);
    }).toList();
    int cmp(String a, String b) => norm(a).compareTo(norm(b));
    list.sort((a, b) {
      if (sort == 1) {
        final c = cmp(_conIt(widget.d, a.conLatin), _conIt(widget.d, b.conLatin));
        if (c != 0) return c;
      } else if (sort == 2) {
        final c = cmp(a.origin, b.origin);
        if (c != 0) return c;
      }
      return cmp(a.name, b.name);
    });
    final origins = all.map((e) => e.origin).toSet().toList()..sort(cmp);
    return ListView(padding: const EdgeInsets.all(12), children: [
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cerca nel catalogo IAU'), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 8),
      SegmentedButton<int>(
        segments: const [ButtonSegment(value: 0, label: Text('Tutti')), ButtonSegment(value: 1, label: Text('Tradizionali')), ButtonSegment(value: 2, label: Text('NameExoWorlds'))],
        selected: {scope},
        onSelectionChanged: (s) => setState(() => scope = s.first),
      ),
      const SizedBox(height: 8),
      SegmentedButton<int>(
        segments: const [ButtonSegment(value: 0, label: Text('A–Z')), ButtonSegment(value: 1, label: Text('Costellazione')), ButtonSegment(value: 2, label: Text('Origine'))],
        selected: {sort},
        onSelectionChanged: (s) => setState(() => sort = s.first),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: origin,
        decoration: const InputDecoration(labelText: 'Origine del nome'),
        items: [const DropdownMenuItem(value: '', child: Text('Tutte le origini')), for (final o in origins) DropdownMenuItem(value: o, child: Text(o))],
        onChanged: (v) => setState(() => origin = v ?? ''),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('${list.length} nomi · «Tradizionali»: nomi storici. «NameExoWorlds»: nomi scelti dal pubblico nelle campagne IAU 2015, 2019 e 2022.', style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ),
      for (final e in list)
        Card(
          child: ListTile(
            title: Text(e.name),
            subtitle: Text('${e.designation} · ${_conIt(widget.d, e.conLatin)}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(e.origin, style: const TextStyle(color: GT.brass, fontSize: 11)),
              if (e.starId.isNotEmpty) const Icon(Icons.north, size: 12, color: Colors.white54),
            ]),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _IauDetail(e, widget.d))),
          ),
        ),
    ]);
  }
}

class _IauDetail extends StatelessWidget {
  final IauName e;
  final StarData d;
  const _IauDetail(this.e, this.d);
  @override
  Widget build(BuildContext context) {
    StarInfo? star;
    for (final s in d.stars) {
      if (s.id == e.starId) star = s;
    }
    return skyScaffold(e.name, [
      infoCard(e.designation, [
        Text(e.name, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600)),
        Text('${e.designation} · ${_conIt(d, e.conLatin)}', style: const TextStyle(color: GT.brass)),
        Text(e.isExo ? 'Campagna NameExoWorlds ${e.exoYear}' : 'Nome tradizionale riconosciuto dalla IAU', style: const TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
      const SizedBox(height: 12),
      infoCard('Dati', [kv('Origine del nome', e.origin), kv('Costellazione', '${_conIt(d, e.conLatin)} (${e.conLatin})'), kv('Designazione', e.designation)]),
      if (e.note.isNotEmpty) ...[
        const SizedBox(height: 12),
        infoCard('Etimologia e storia (testo originale in inglese)', [Text(e.note)]),
      ],
      const SizedBox(height: 12),
      if (star != null)
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StarDetail(star!, d))),
          icon: const Icon(Icons.north),
          label: const Text('Posizione in cielo, orari e storia in italiano'),
        )
      else
        const Text('Questo nome non è ancora nel catalogo con coordinate, quindi non è disegnato su astrolabio e planetario.', style: TextStyle(color: Colors.white54, fontSize: 12)),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('Elenco dei nomi: IAU Working Group on Star Names. Testi: Wikipedia, «List of proper names of stars», licenza CC BY-SA 4.0.', style: TextStyle(color: Colors.white54, fontSize: 11)),
      ),
    ]);
  }
}

// ---------------------------------------------------------- Costellazioni antiche

class AncientListScreen extends StatelessWidget {
  const AncientListScreen({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
        future: rootBundle.loadString('assets/dati/antiche.json').then((s) => jsonDecode(s) as List),
        builder: (c, snap) {
          if (snap.data == null) return const Center(child: CircularProgressIndicator());
          final items = [...snap.data!]..sort((a, b) => (a['year'] as int).compareTo(b['year'] as int));
          return ListView(padding: const EdgeInsets.all(12), children: [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Costellazioni proposte in passato e non più riconosciute dalla IAU. Per ognuna: dove si trovava, una mappa e la storia.', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ),
            for (final a in items)
              Card(
                child: ListTile(
                  title: Text(a['italian'] as String),
                  subtitle: Text('${a['latin']} · ${a['author']}, ${a['year']}'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _AncientDetail(a as Map<String, dynamic>))),
                ),
              ),
          ]);
        },
      );
}

class _AncientDetail extends StatelessWidget {
  final Map<String, dynamic> a;
  const _AncientDetail(this.a);
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: rootBundle.loadString('assets/dati/antiche_mappe.json').then((s) => jsonDecode(s) as Map<String, dynamic>),
        builder: (c, snap) {
          final map = snap.data?[a['id']] as Map<String, dynamic>?;
          return skyScaffold(a['italian'] as String, [
            infoCard(a['latin'] as String, [
              Text(a['italian'] as String, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
              Text('${a['author']}, ${a['year']}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
            if (map != null) ...[
              const SizedBox(height: 12),
              infoCard('Dove si trovava', [
                AspectRatio(aspectRatio: 1, child: CustomPaint(painter: ChartPainter(map))),
                const SizedBox(height: 6),
                Text(a['where'] as String),
                const Text('Il cerchio rosso indica la zona occupata dalla costellazione; le linee dorate sono i confini delle costellazioni moderne.', style: TextStyle(color: Colors.white54, fontSize: 11)),
              ]),
            ],
            const SizedBox(height: 12),
            infoCard('Storia', [Text(a['story'] as String)]),
            const SizedBox(height: 12),
            if (a['hev'] == true) ArtCard(title: 'Incisione di Hevelius (1690)', files: [('ancient_${a['id']}.png', a['italian'] as String)], note: 'Dalla «Firmamentum Sobiescianum» di Johannes Hevelius, atlante pubblicato postumo nel 1690.'),
            ArtCard(title: 'Bayer, Uranometria (1603)', files: [('bayer_${a['id']}.jpg', 'Bayer · ${a['italian']}')], note: a['bayer'] as String, always: true, textOnlyIfMissing: true),
            HistoricCards(id: a['id'] as String, name: a['italian'] as String, ancient: true),
          ]);
        },
      );
}

class ChartPainter extends CustomPainter {
  final Map<String, dynamic> d;
  final double? fieldOverride;
  final double labelMax;
  ChartPainter(this.d, {this.fieldOverride, this.labelMax = 4.2});

  @override
  void paint(Canvas canvas, Size size) {
    final c = d['c'] as List;
    final ra0 = (c[0] as num).toDouble() * rad, de0 = (c[1] as num).toDouble() * rad;
    final field = fieldOverride ?? ((d['w'] ?? 30) as num).toDouble();
    final half = size.width / 2;
    final scale = half / (2 * m.tan(field * rad / 4));
    final ctr = size.center(Offset.zero);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0B1210));
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    Offset pt(num ra, num dec) {
      final a = ra.toDouble() * rad, dd = dec.toDouble() * rad, da = a - ra0;
      final k = 2 / (1 + m.sin(de0) * m.sin(dd) + m.cos(de0) * m.cos(dd) * m.cos(da));
      final x = k * m.cos(dd) * m.sin(da);
      final y = k * (m.cos(de0) * m.sin(dd) - m.sin(de0) * m.cos(dd) * m.cos(da));
      return Offset(ctr.dx - scale * x, ctr.dy - scale * y);
    }

    Path poly(List l) {
      final p = Path();
      for (var i = 0; i < l.length; i++) {
        final q = pt(l[i][0] as num, l[i][1] as num);
        i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      return p;
    }

    final bp = Paint()..style = PaintingStyle.stroke..color = GT.brass.withOpacity(0.55)..strokeWidth = 1;
    for (final b in (d['b'] as List? ?? [])) {
      canvas.drawPath(poly(b as List), bp);
    }
    final lp = Paint()..style = PaintingStyle.stroke..color = const Color(0x8073A6F2)..strokeWidth = 1;
    for (final l in (d['l'] as List? ?? [])) {
      canvas.drawPath(poly(l as List), lp);
    }
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final s in (d['s'] as List? ?? [])) {
      final mag = (s[2] as num).toDouble();
      if (mag > 6.0) continue;
      final p = pt(s[0] as num, s[1] as num);
      canvas.drawCircle(p, m.max(0.8, 3.6 - 0.5 * mag), Paint()..color = Colors.white);
      if (s.length > 3 && s[3].toString().isNotEmpty && mag <= labelMax) {
        tp.text = TextSpan(text: s[3].toString(), style: const TextStyle(fontSize: 9, color: Colors.white70));
        tp.layout();
        tp.paint(canvas, p + const Offset(4, -5));
      }
    }
    for (final n in (d['nm'] as List? ?? [])) {
      final p = pt(n[0] as num, n[1] as num);
      tp.text = TextSpan(text: n[2].toString(), style: TextStyle(fontSize: 9, color: GT.brass.withOpacity(0.8), fontStyle: FontStyle.italic));
      tp.layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
    final r = ((d['r'] ?? 0) as num).toDouble();
    if (r > 0) {
      final rr = 2 * m.tan(r * rad / 2) * scale;
      canvas.drawCircle(ctr, rr, Paint()..style = PaintingStyle.stroke..color = GT.signal..strokeWidth = 2);
    }
    canvas.restore();
    canvas.drawRect(Offset.zero & size, Paint()..style = PaintingStyle.stroke..color = Colors.white24);
  }

  @override
  bool shouldRepaint(ChartPainter o) => false;
}

// ------------------------------------------------- Schede lunghe delle costellazioni

class LongTexts extends StatelessWidget {
  final String id;
  const LongTexts(this.id, {super.key});
  static Map<String, dynamic>? _cache;
  static Future<Map<String, dynamic>> _load() async => _cache ??= jsonDecode(await rootBundle.loadString('assets/dati/costellazioni_lunghe.json')) as Map<String, dynamic>;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _load(),
        builder: (c, snap) {
          final d = snap.data?[id] as Map<String, dynamic>?;
          if (d == null) return const SizedBox.shrink();
          const st = TextStyle(height: 1.45);
          Widget sec(String t, String k) => (d[k] as String).isEmpty
              ? const SizedBox.shrink()
              : Padding(padding: const EdgeInsets.only(top: 12), child: infoCard(t, [Text(d[k] as String, style: st)]));
          final objs = d['objects'] as List;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            sec('Il mito in dettaglio', 'myth'),
            sec('Storia culturale', 'history'),
            sec('Letteratura e arte', 'lit'),
            sec('Astronomia', 'science'),
            if (objs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: infoCard('Oggetti notevoli', [
                  for (final o in objs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if ((o[3] as String).isNotEmpty) WikiPhoto(o[3] as String),
                        Text(o[0] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(o[1] as String, style: const TextStyle(color: GT.brass, fontSize: 12)),
                        const SizedBox(height: 2),
                        Text(o[2] as String, style: st),
                      ]),
                    ),
                ]),
              ),
          ]);
        },
      );
}

/// Foto dell'oggetto da Wikipedia (it), caricata al momento: nessuna immagine di terzi è inclusa nell'app.
class WikiPhoto extends StatefulWidget {
  final String title;
  const WikiPhoto(this.title, {super.key});
  @override
  State<WikiPhoto> createState() => _WikiPhotoState();
}

class _WikiPhotoState extends State<WikiPhoto> {
  static final _cache = <String, Map<String, String>?>{};
  Map<String, String>? info;
  bool done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = widget.title;
    if (_cache.containsKey(t)) {
      info = _cache[t];
      done = true;
      return;
    }
    try {
      final r = await http
          .get(Uri.parse('https://it.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(t)}'), headers: {'User-Agent': 'GeoTrek/1.0'})
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        final src = (j['thumbnail']?['source'] ?? j['originalimage']?['source']) as String?;
        final page = j['content_urls']?['desktop']?['page'] as String?;
        if (src != null) _cache[t] = {'src': src, 'page': page ?? 'https://it.wikipedia.org/wiki/${Uri.encodeComponent(t)}'};
      }
    } catch (_) {}
    _cache.putIfAbsent(t, () => null);
    info = _cache[t];
    done = true;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final i = info;
    if (i == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(i['src']!, fit: BoxFit.cover, width: double.infinity, height: 190, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
        InkWell(
          onTap: () => launchUrl(Uri.parse(i['page']!), mode: LaunchMode.externalApplication),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text('Foto da Wikipedia / Wikimedia Commons · autore e licenza nella pagina', style: TextStyle(color: GT.teal, fontSize: 11)),
          ),
        ),
      ]),
    );
  }
}
