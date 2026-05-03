import 'package:flutter/material.dart';

void main() {
  runApp(const HelpyApp());
}

class HelpyApp extends StatelessWidget {
  const HelpyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HELPY',
      theme: ThemeData(useMaterial3: true),
      home: const Scaffold(
        body: Center(child: Text('HELPY')),
      ),
    );
  }
}
