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
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final g in toolGroups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                    child: Text(g.title, style: TextStyle(color: g.tint, fontWeight: FontWeight.w600)),
                  ),
                  LayoutBuilder(builder: (context, c) {
                    final cols = c.maxWidth > 700 ? 3 : 2;
                    final w = (c.maxWidth - (cols - 1) * 10) / cols;
                    return Wrap(spacing: 10, runSpacing: 10, children: [
                      for (final t in g.tools)
                        SizedBox(width: w, child: _Tile(tool: t, tint: g.tint, enabled: !caps.ready || caps.has(t.need))),
                    ]);
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final Tool tool;
  final Color tint;
  final bool enabled;
  const _Tile({required this.tool, required this.tint, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final color = enabled ? tint : Colors.white24;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (!enabled) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(const SnackBar(content: Text('Non disponibile su questo dispositivo')));
              return;
            }
            Navigator.of(context).push(MaterialPageRoute(builder: (c) => screenFor(c, tool)));
          },
          child: Container(
            height: 96,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color.withOpacity(0.28), color.withOpacity(0.06)],
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(tool.icon, color: color),
              const Spacer(),
              Text(tool.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(enabled ? tool.hint : 'Non disponibile su questo dispositivo',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white54)),
            ]),
          ),
        ),
      ),
    );
  }
}
