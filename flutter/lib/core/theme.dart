import 'package:flutter/material.dart';

/// Stessa tavolozza dell'app iOS (Theme.swift).
class GT {
  static const ink = Color.fromRGBO(14, 21, 19, 1);
  static const inkLift = Color.fromRGBO(23, 32, 29, 1);
  static const brass = Color.fromRGBO(201, 163, 74, 1);
  static const paper = Color.fromRGBO(240, 230, 209, 1);
  static const teal = Color.fromRGBO(41, 133, 128, 1);
  static const signal = Color.fromRGBO(217, 66, 46, 1);

  static const background = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [inkLift, ink],
    ),
  );

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: brass,
      brightness: Brightness.dark,
    ).copyWith(primary: brass, secondary: teal, surface: inkLift, error: signal);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: ink,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: paper,
      ),
      cardTheme: CardThemeData(
        color: inkLift,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      textTheme: ThemeData.dark().textTheme.apply(bodyColor: paper, displayColor: paper),
    );
  }
}
