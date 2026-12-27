import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import 'units_data.dart';
import 'units_model.dart';

String formatConverted(double v) {
  if (!v.isFinite) return '–';
  if (v == 0) return '0';
  final a = v.abs();
  String s;
  if (a >= 1e-4 && a < 1e12) {
    s = double.parse(v.toStringAsPrecision(8)).toString();
    if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
    if (s.contains('e')) s = v.toStringAsPrecision(8);
  } else {
    s = v.toStringAsExponential(5);
  }
  return s.replaceAll('.', ',');
}

class UnitsScreen extends StatefulWidget {
  const UnitsScreen({super.key});
  @override
  State<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends State<UnitsScreen> {
  int cat = 0;
  late String fromId = unitCategories[0].defaultFrom;
  final ctrl = TextEditingController(text: '1');

  UnitCategory get category => unitCategories[cat];
  UnitDef get from => category.units.firstWhere((u) => u.id == fromId, orElse: () => category.units.first);
  double? get value => double.tryParse(ctrl.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Scaffold(
      appBar: AppBar(title: const Text('Convertitore')),
      body: Container(
        decoration: GT.background,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: unitCategories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => ChoiceChip(
                      label: Text(unitCategories[i].title),
                      selected: i == cat,
                      selectedColor: GT.brass,
                      labelStyle: TextStyle(color: i == cat ? Colors.black : GT.paper),
                      onSelected: (_) => setState(() {
                        cat = i;
                        fromId = unitCategories[i].defaultFrom;
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Da convertire', style: TextStyle(color: Colors.white60, fontSize: 13)),
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: ctrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w600),
                            decoration: const InputDecoration(border: InputBorder.none, hintText: 'Valore'),
                          ),
                        ),
                        DropdownButton<String>(
                          value: from.id,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final u in category.units)
                              DropdownMenuItem(value: u.id, child: Text('${u.name} (${u.symbol})')),
                          ],
                          selectedItemBuilder: (_) => [for (final u in category.units) Center(child: Text(u.symbol))],
                          onChanged: (x) => setState(() => fromId = x ?? fromId),
                        ),
                      ]),
                      Text(from.name, style: const TextStyle(color: GT.brass, fontSize: 12)),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: v == null
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text('Scrivi un numero per vedere le conversioni.'),
                          )
                        : Column(children: [
                            for (final u in category.units.where((u) => u.id != fromId))
                              _row(context, u, formatConverted(u.fromBase(from.toBase(v)))),
                          ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, UnitDef u, String out) => InkWell(
        onTap: () {
          Clipboard.setData(ClipboardData(text: out));
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('Copiato: $out ${u.symbol}'), duration: const Duration(milliseconds: 1400)));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.name),
                Text(u.symbol, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ]),
            ),
            Text(out, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}

