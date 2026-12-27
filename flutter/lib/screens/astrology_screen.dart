import 'dart:math' as m;
import 'package:flutter/material.dart';
import '../core/astrology.dart';
import '../core/chinese.dart' as cn;
import '../core/fmt.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import 'sky_common.dart';

class AstrologyScreen extends StatefulWidget {
  const AstrologyScreen({super.key});
  @override
  State<AstrologyScreen> createState() => _AstrologyScreenState();
}

class _AstrologyScreenState extends State<AstrologyScreen> {
  int mode = 1; // 0 tema di nascita, 1 cielo di adesso
  HouseSystem system = HouseSystem.placidus;
  DateTime birth = DateTime(1990, 1, 1, 12, 0);
  final latC = TextEditingController();
  final lonC = TextEditingController();
  bool placeInit = false;

  @override
  void dispose() {
    latC.dispose();
    lonC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).place;
    if (!placeInit) {
      latC.text = p.lat.toStringAsFixed(4);
      lonC.text = p.lon.toStringAsFixed(4);
      placeInit = true;
    }
    final lat = mode == 1 ? p.lat : (double.tryParse(latC.text.replaceAll(',', '.')) ?? p.lat);
    final lon = mode == 1 ? p.lon : (double.tryParse(lonC.text.replaceAll(',', '.')) ?? p.lon);
    final date = mode == 1 ? DateTime.now() : birth;
    final isCn = mode == 2;
    final c = computeChart(date, lat.clamp(-89.0, 89.0), lon, system);
    return skyScaffold('Astrologia', [
      SegmentedButton<int>(
        segments: const [ButtonSegment(value: 1, label: Text('Cielo di adesso')), ButtonSegment(value: 0, label: Text('Tema di nascita')), ButtonSegment(value: 2, label: Text('Cinese'))],
        selected: {mode},
        onSelectionChanged: (s) => setState(() => mode = s.first),
      ),
      const SizedBox(height: 12),
      if (mode != 1)
        infoCard('Dati di nascita', [
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text('${birth.day}/${two(birth.month)}/${birth.year}'),
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: birth, firstDate: DateTime(1900), lastDate: DateTime(2200));
                  if (d != null) setState(() => birth = DateTime(d.year, d.month, d.day, birth.hour, birth.minute));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(hm(birth)),
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: birth.hour, minute: birth.minute));
                  if (t != null) setState(() => birth = DateTime(birth.year, birth.month, birth.day, t.hour, t.minute));
                },
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: latC, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Latitudine (N +)'), keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: lonC, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Longitudine (E +)'), keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true))),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Ora e data sono interpretate con il fuso orario di questo dispositivo (compresa l\'ora legale). Per una nascita in un altro fuso, usa l\'equivalente nell\'ora locale del dispositivo. L\'ora conta: l\'ascendente cambia di circa un segno ogni due ore.',
                style: TextStyle(color: Colors.white54, fontSize: 11)),
          ),
        ]),
      if (isCn) ..._chinese(birth),
      if (!isCn) ...[
      const SizedBox(height: 8),
      DropdownButtonFormField<HouseSystem>(
        value: system,
        decoration: const InputDecoration(labelText: 'Sistema delle case'),
        items: [for (final s in HouseSystem.values) DropdownMenuItem(value: s, child: Text(s.title))],
        onChanged: (v) => setState(() => system = v ?? system),
      ),
      const SizedBox(height: 12),
      if (c.fellBack) const Padding(padding: EdgeInsets.all(8), child: Text('A questa latitudine le case di Placidus non si possono calcolare: ho usato il metodo di Porfirio.', style: TextStyle(color: GT.signal, fontSize: 12))),
      infoCard('I tre punti principali', [
        _three('Sole', c.point(ChartBody.sun)!.longitude),
        _three('Luna', c.point(ChartBody.moon)!.longitude),
        _three('Ascendente', c.ascendant),
        _three('Medio Cielo', c.midheaven),
      ]),
      const SizedBox(height: 12),
      Card(child: Padding(padding: const EdgeInsets.all(8), child: SizedBox(height: 340, child: CustomPaint(size: Size.infinite, painter: _WheelPainter(c))))),
      const Padding(
        padding: EdgeInsets.all(6),
        child: Text('L\'ascendente è a sinistra, il Medio Cielo in alto; i segni procedono in senso antiorario.', style: TextStyle(color: Colors.white54, fontSize: 11)),
      ),
      infoCard('Pianeti nei segni e nelle case', [
        for (final pt in c.points)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 34, child: Text(pt.body.glyph, style: const TextStyle(fontSize: 20))),
              Expanded(child: Text('${pt.body.title}${pt.retrograde && pt.body != ChartBody.node ? ' ℞' : ''}')),
              Text('${signOf(pt.longitude).glyph} ${formatLon(pt.longitude)}  ·  casa ${pt.house}', style: const TextStyle(fontSize: 12)),
            ]),
          ),
      ]),
      const SizedBox(height: 12),
      infoCard('Le dodici case (${c.system.title})', [
        for (var i = 0; i < 12; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 26, child: Text('${i + 1}', style: const TextStyle(color: GT.brass, fontWeight: FontWeight.w700))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${signOf(c.cusps[i]).glyph} ${formatLon(c.cusps[i])}'),
                  Text(houseThemes[i], style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ]),
              ),
            ]),
          ),
      ]),
      const SizedBox(height: 12),
      infoCard('Aspetti principali', [
        if (c.aspects.isEmpty) const Text('Nessun aspetto entro gli orbi usati.'),
        for (final a in c.aspects.take(24))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Expanded(child: Text('${a.a.glyph} ${a.a.title}  ${a.name}  ${a.b.glyph} ${a.b.title}', style: const TextStyle(fontSize: 13))),
              Text('${fnum(a.orb, 1)}°', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ]),
          ),
        const Text('Orbi: congiunzione e opposizione 8°, trigono e quadrato 6°, sestile 4°.', style: TextStyle(color: Colors.white54, fontSize: 11)),
      ]),
      ],
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('I calcoli sono astronomici: posizioni apparenti dei corpi sull\'eclittica (zodiaco tropicale). L\'interpretazione astrologica non ha fondamento scientifico: qui è un\'informazione di cultura e tradizione.',
            style: TextStyle(color: Colors.white54, fontSize: 11)),
      ),
    ]);
  }

  List<Widget> _chinese(DateTime d) {
    final r = cn.chineseReading(d);
    final el = cn.elementNames[r.yearStem ~/ 2];
    final total = r.elementCount.fold<int>(0, (a, b) => a + b).clamp(1, 99);
    final missing = [for (var i = 0; i < 5; i++) if (r.elementCount[i] == 0) cn.elementNames[i]];
    final trine = cn.trine(r.animal).where((x) => x != r.animal).toList();
    String names(List<int> l) => l.map((i) => '${cn.animalEmoji[i]} ${cn.animals[i]}').join('   ');
    const titles = ['Ora', 'Giorno', 'Mese', 'Anno'];
    final ps = r.pillars;
    final dp = r.day;
    return [
      const SizedBox(height: 12),
      infoCard('Oroscopo cinese', [
        Row(children: [
          Text(cn.animalEmoji[r.animal], style: const TextStyle(fontSize: 52)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${cn.animals[r.animal]} di $el', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              Text('${r.yearStem % 2 == 0 ? 'Yang' : 'Yin'} · anno ${cn.stemChars[r.yearStem]}${cn.branchChars[r.animal]} (${cn.stemPinyin[r.yearStem]} ${cn.branchPinyin[r.animal]})',
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Text(cn.animalTraits[r.animal]),
        const SizedBox(height: 6),
        Text(cn.elementTexts[r.yearStem ~/ 2], style: const TextStyle(color: Colors.white60, fontSize: 12)),
        const Divider(),
        kv('Data lunare', 'giorno ${r.lunarDay} del mese ${r.lunarMonth}${r.leap ? ' (bisestile)' : ''}'),
        kv('Capodanno di quell\'anno', '${r.newYear.day}/${two(r.newYear.month)}/${r.newYear.year}'),
      ]),
      const SizedBox(height: 12),
      infoCard('I quattro pilastri (BaZi)', [
        Row(children: [
          for (var i = 0; i < 4; i++)
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(3),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: i == 1 ? GT.brass.withOpacity(0.18) : Colors.white10, borderRadius: BorderRadius.circular(12)),
                child: Column(children: [
                  Text(titles[i], style: const TextStyle(color: Colors.white60, fontSize: 10)),
                  Text(cn.stemChars[ps[i].stem], style: const TextStyle(fontSize: 28)),
                  Text(cn.branchChars[ps[i].branch], style: const TextStyle(fontSize: 28)),
                  Text('${cn.stemPinyin[ps[i].stem]} ${cn.branchPinyin[ps[i].branch]}', style: const TextStyle(fontSize: 9, color: Colors.white60)),
                  Text('${cn.elementNames[ps[i].stemElement]} · ${cn.animals[ps[i].branch]}', style: const TextStyle(fontSize: 9), textAlign: TextAlign.center),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Text('Il «Maestro del giorno» (evidenziato) è ${cn.stemChars[dp.stem]} ${cn.stemPinyin[dp.stem]}: ${cn.elementNames[dp.stemElement]} ${dp.isYang ? 'Yang' : 'Yin'}, considerato il nucleo della personalità.',
            style: const TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
      const SizedBox(height: 12),
      infoCard('Equilibrio dei cinque elementi', [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 110, child: Text('${cn.elementGlyph[i]} ${cn.elementNames[i]}')),
              Expanded(child: LinearProgressIndicator(value: r.elementCount[i] / total, minHeight: 8, borderRadius: BorderRadius.circular(4), color: GT.brass, backgroundColor: Colors.white12)),
              SizedBox(width: 24, child: Text('${r.elementCount[i]}', textAlign: TextAlign.right)),
            ]),
          ),
        Text(missing.isEmpty ? 'Tutti e cinque gli elementi sono presenti negli otto caratteri.' : 'Assenti negli otto caratteri: ${missing.join(', ')}.', style: const TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
      const SizedBox(height: 12),
      infoCard('Affinità e contrasti', [
        kv('Alleati (triade)', names(trine)),
        kv('Amico segreto', names([cn.secretFriend(r.animal)])),
        kv('In contrasto', names([cn.clashOf(r.animal)])),
      ]),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('L\'animale è quello dell\'anno lunare (il Capodanno cade fra il 21 gennaio e il 20 febbraio). I quattro pilastri usano i termini solari: l\'anno cambia a Lichun (circa 4 febbraio). Per l\'ora si toglie l\'ora legale. È tradizione culturale, senza fondamento scientifico.',
            style: TextStyle(color: Colors.white54, fontSize: 11)),
      ),
    ];
  }

  Widget _three(String label, double lon) {
    final s = signOf(lon);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.white70))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s.glyph} ${formatLon(lon)}', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${s.element} · ${s.modality} · governato da ${s.ruler}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ]),
        ),
      ]),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final NatalChart c;
  _WheelPainter(this.c);

  // l'ascendente a sinistra, longitudini in senso antiorario
  Offset pt(Offset ctr, double r, double lon) {
    final a = (180 - (lon - c.ascendant)) * m.pi / 180;
    return Offset(ctr.dx + r * m.cos(a), ctr.dy - r * m.sin(a));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final outer = m.min(size.width, size.height) / 2 - 6;
    final signR = outer * 0.88, planetR = outer * 0.70, inner = outer * 0.42;
    final line = Paint()..style = PaintingStyle.stroke..color = Colors.white30;
    canvas.drawCircle(ctr, outer, line..color = GT.brass.withOpacity(0.8));
    canvas.drawCircle(ctr, signR, line..color = Colors.white30);
    canvas.drawCircle(ctr, inner, line);
    final tp = TextPainter(textDirection: TextDirection.ltr);
    void text(String t, Offset o, double sz, Color col) {
      tp.text = TextSpan(text: t, style: TextStyle(fontSize: sz, color: col));
      tp.layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }

    for (var i = 0; i < 12; i++) {
      final l = i * 30.0;
      canvas.drawLine(pt(ctr, signR, l), pt(ctr, outer, l), Paint()..color = Colors.white30);
      text(zodiacSigns[i].glyph, pt(ctr, (outer + signR) / 2, l + 15), outer * 0.09, GT.paper);
    }
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(pt(ctr, inner, c.cusps[i]), pt(ctr, signR, c.cusps[i]), Paint()..color = (i % 3 == 0 ? GT.brass : Colors.white24)..strokeWidth = i % 3 == 0 ? 2 : 1);
      final next = c.cusps[(i + 1) % 12];
      final mid = c.cusps[i] + norm(next - c.cusps[i]) / 2;
      text('${i + 1}', pt(ctr, inner * 0.8, mid), outer * 0.05, Colors.white54);
    }
    // aspetti
    final byBody = {for (final p in c.points) p.body: p};
    for (final a in c.aspects) {
      if (a.name == 'congiunzione') continue;
      final col = (a.name == 'quadrato' || a.name == 'opposizione') ? GT.signal : GT.teal;
      canvas.drawLine(pt(ctr, inner, byBody[a.a]!.longitude), pt(ctr, inner, byBody[a.b]!.longitude), Paint()..color = col.withOpacity(0.55));
    }
    for (final p in c.points) {
      canvas.drawCircle(pt(ctr, signR, p.longitude), 2.5, Paint()..color = GT.brass);
      text(p.body.glyph, pt(ctr, planetR, p.longitude), outer * 0.085, GT.brass);
    }
    text('ASC', pt(ctr, outer + 0, c.ascendant) + const Offset(10, 0), outer * 0.05, GT.signal);
    text('MC', pt(ctr, outer + 0, c.midheaven) + const Offset(0, -9), outer * 0.05, GT.signal);
  }

  double norm(double d) => ((d % 360) + 360) % 360;

  @override
  bool shouldRepaint(_WheelPainter o) => true;
}
