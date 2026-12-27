import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../tools/saints.dart';

const _mesi = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
const _giorni = ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'];

String dateLabel(DateTime d) => '${_giorni[d.weekday - 1]} ${d.day} ${_mesi[d.month - 1]} ${d.year}';

class AlmanacScreen extends StatefulWidget {
  const AlmanacScreen({super.key});
  @override
  State<AlmanacScreen> createState() => _AlmanacScreenState();
}

class _AlmanacScreenState extends State<AlmanacScreen> {
  DateTime date = DateTime.now();
  SaintsCalendar? cal;
  final nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    SaintsCalendar.load().then((c) => mounted ? setState(() => cal = c) : null);
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    super.dispose();
  }

  void _shift(int days) => setState(() => date = date.add(Duration(days: days)));

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      locale: const Locale('it'),
    );
    if (d != null) setState(() => date = d);
  }

  @override
  Widget build(BuildContext context) {
    final c = cal;
    return Scaffold(
      appBar: AppBar(title: const Text('Almanacco')),
      body: Container(
        decoration: GT.background,
        child: c == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    _dateBar(),
                    const SizedBox(height: 12),
                    ..._day(c),
                    const SizedBox(height: 12),
                    _nameSearch(c),
                  ]),
                ),
              ),
      ),
    );
  }

  Widget _dateBar() => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(children: [
            IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: TextButton(
                onPressed: _pick,
                child: Text(dateLabel(date), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: GT.paper)),
              ),
            ),
            IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
            IconButton(onPressed: () => setState(() => date = DateTime.now()), icon: const Icon(Icons.today)),
          ]),
        ),
      );

  List<Widget> _day(SaintsCalendar c) {
    final k = SaintsCalendar.key(date);
    final d = c.days[k];
    if (d == null) return [const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Nessun dato per questo giorno.')))];
    final lives = c.lives[k] ?? [];
    return [
      _section('Calendario ordinario (Novus Ordo)', [
        if (!d.novus.isEmpty) _rito(d.novus) else const Text('Feria / nessuna memoria obbligatoria', style: TextStyle(color: Colors.white54)),
        for (final s in d.santi) Text('• $s'),
      ]),
      if (!d.vetus.isEmpty) _section('Forma straordinaria (Vetus Ordo)', [_rito(d.vetus)]),
      if (d.onomastici.isNotEmpty)
        _section('Onomastici', [Text(d.onomastici.join(' · '), style: const TextStyle(height: 1.5))]),
      if (lives.isNotEmpty)
        _section('Vita dei santi', [
          for (final l in lives)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(l.nome),
              subtitle: l.titolo == null ? null : Text(l.titolo!, style: const TextStyle(fontSize: 12)),
              children: [_life(l)],
            ),
        ]),
      if (d.martirologio.isNotEmpty)
        Card(
          child: ExpansionTile(
            title: const Text('Martirologio Romano'),
            subtitle: Text('${d.martirologio.length} santi e beati'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final n in d.martirologio) Text('• $n')],
          ),
        ),
      if (d.martirologioVetus.isNotEmpty)
        Card(
          child: ExpansionTile(
            title: const Text('Martirologio (forma straordinaria)'),
            subtitle: Text('${d.martirologioVetus.length} voci'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final n in d.martirologioVetus) Text('• $n')],
          ),
        ),
    ];
  }

  Widget _rito(Rito r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.titolo ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        if (r.grado != null && r.grado!.isNotEmpty) Text(r.grado!, style: const TextStyle(color: GT.brass, fontSize: 12)),
      ]);

  Widget _life(SaintLife l) {
    Widget row(String t, String? v) => v == null || v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(color: GT.brass, fontSize: 12)),
              Text(v, style: const TextStyle(height: 1.4)),
            ]),
          );
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row('Epoca', l.epoca),
        row('Patronato', l.patronati),
        row('Simboli', l.simboli),
        row('Vita', l.vita),
        row('Dagli scritti${l.fonteScritto == null ? '' : ' — ${l.fonteScritto}'}', l.scritto),
      ]),
    );
  }

  Widget _section(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white60, fontSize: 13)),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  Widget _nameSearch(SaintsCalendar c) {
    final found = c.daysForName(nameCtrl.text);
    return _section('Quando cade il tuo onomastico?', [
      TextField(
        controller: nameCtrl,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'Scrivi un nome (es. Francesco)', prefixIcon: Icon(Icons.search)),
      ),
      if (nameCtrl.text.trim().length >= 2) ...[
        const SizedBox(height: 8),
        if (found.isEmpty) const Text('Nessun risultato.', style: TextStyle(color: Colors.white54)),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final k in found)
            ActionChip(
              label: Text('${int.parse(k.substring(3))} ${_mesi[int.parse(k.substring(0, 2)) - 1]}'),
              onPressed: () => setState(() => date = DateTime(date.year, int.parse(k.substring(0, 2)), int.parse(k.substring(3)))),
            ),
        ]),
      ],
    ]);
  }
}
