import 'package:flutter/material.dart';
import '../core/theme.dart';

Widget skyScaffold(String title, List<Widget> children) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Container(
        decoration: GT.background,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(padding: const EdgeInsets.all(16), children: children),
          ),
        ),
      ),
    );

Widget infoCard(String title, List<Widget> children) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white60, fontSize: 13)),
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );

Widget kv(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(k, style: const TextStyle(color: Colors.white70))),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );
