import 'package:flutter/material.dart';
import '../core/scope.dart';
import '../tools/registry.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final caps = AppScope.of(context).caps;
    return ListenableBuilder(
      listenable: caps,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Strumenti')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final g in toolGroups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                    child: Text(g.title, style: TextStyle(color: g.tint, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                  for (final row in g.rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _rowView(context, g, row, caps),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rowView(BuildContext context, ToolGroup g, ToolRow row, dynamic caps) {
    bool ok(Tool t) => !caps.ready || caps.has(t.need);
    Widget big(Tool t) => Expanded(child: _Tile(tool: t, tint: _shift(g, t), enabled: ok(t), kind: _K.big));
    switch (row.kind) {
      case RowKind.pair:
        return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [big(row.tools[0]), const SizedBox(width: 10), big(row.tools[1])]));
      case RowKind.featured:
        return SizedBox(
          height: 118,
          child: Row(children: [
            big(row.tools[0]),
            const SizedBox(width: 10),
            Expanded(
              child: Column(children: [
                for (var i = 1; i < row.tools.length; i++) ...[
                  if (i > 1) const SizedBox(height: 10),
                  Expanded(child: _Tile(tool: row.tools[i], tint: _shift(g, row.tools[i]), enabled: ok(row.tools[i]), kind: _K.wide)),
                ],
              ]),
            ),
          ]),
        );
      case RowKind.small:
        return Row(children: [
          for (var i = 0; i < row.tools.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: _Tile(tool: row.tools[i], tint: _shift(g, row.tools[i]), enabled: ok(row.tools[i]), kind: _K.small)),
          ],
        ]);
    }
  }

  /// Piccola variazione di tinta secondo la posizione nel gruppo, come su iOS.
  Color _shift(ToolGroup g, Tool t) {
    if (t.tint != null) return t.tint!;
    final i = g.all.indexOf(t);
    final hsv = HSVColor.fromColor(g.tint);
    final h = ((hsv.hue / 360 + (i % 6 - 2.5) * 0.022) % 1 + 1) % 1;
    final v = (hsv.value + (i % 2 == 0 ? 0.04 : -0.03)).clamp(0.0, 1.0);
    return hsv.withHue(h * 360).withValue(v).toColor();
  }
}

enum _K { big, wide, small }

class _Tile extends StatelessWidget {
  final Tool tool;
  final Color tint;
  final bool enabled;
  final _K kind;
  const _Tile({required this.tool, required this.tint, required this.enabled, required this.kind});

  @override
  Widget build(BuildContext context) {
    final c = enabled ? tint : Colors.white30;
    Widget icon(double size) => ShaderMask(
          shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_lighter(c), c]).createShader(r),
          child: Icon(tool.icon, size: size, color: Colors.white),
        );
    final hint = enabled ? tool.hint : 'Non disponibile su questo dispositivo';
    Widget content;
    switch (kind) {
      case _K.big:
        content = Container(
          constraints: const BoxConstraints(minHeight: 118),
          padding: const EdgeInsets.all(12),
          alignment: Alignment.topLeft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(height: 40, child: Align(alignment: Alignment.centerLeft, child: icon(34))),
            const SizedBox(height: 14),
            Text(tool.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            if (hint.isNotEmpty) Text(hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white54)),
          ]),
        );
      case _K.wide:
        content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(children: [
            SizedBox(width: 28, child: icon(20)),
            const SizedBox(width: 6),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tool.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                if (hint.isNotEmpty) Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white54)),
              ]),
            ),
          ]),
        );
      case _K.small:
        content = Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            icon(22),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tool.label, maxLines: 1, style: const TextStyle(fontSize: 12))),
            if (!enabled) const Text('non disponibile', maxLines: 1, style: TextStyle(fontSize: 8.5, color: Colors.white54)),
          ]),
        );
    }
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            if (!enabled) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(tool.need.name == 'lidar' ? 'Il Metro usa il LiDAR: è disponibile solo su iPhone e iPad Pro.' : 'Sensore non disponibile su questo dispositivo')));
              return;
            }
            Navigator.of(context).push(MaterialPageRoute(builder: (c) => screenFor(c, tool)));
          },
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.withOpacity(0.40), c.withOpacity(0.10)]),
              border: Border.all(color: c.withOpacity(0.35)),
            ),
            child: content,
          ),
        ),
      ),
    );
  }

  Color _lighter(Color c) {
    final h = HSVColor.fromColor(c);
    return h.withValue((h.value + 0.22).clamp(0.0, 1.0)).toColor();
  }
}

