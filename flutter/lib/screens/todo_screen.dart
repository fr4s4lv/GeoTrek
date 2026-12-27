import 'package:flutter/material.dart';

/// Segnaposto temporaneo per gli strumenti non ancora portati dalla versione iOS.
class TodoScreen extends StatelessWidget {
  final String title;
  const TodoScreen({super.key, required this.title});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Questo strumento verrà portato dalla versione iOS in uno dei prossimi aggiornamenti.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ),
      );
}
