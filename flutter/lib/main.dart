import 'package:flutter/material.dart';

void main() {
  runApp(const CaloriqApp());
}

/// Placeholder until the screens are ported; it only proves that the build installs and starts.
class CaloriqApp extends StatelessWidget {
  const CaloriqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Caloriq',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF047857)),
      darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF047857), brightness: Brightness.dark),
      home: const Scaffold(body: Center(child: Text('Caloriq'))),
    );
  }
}
