import 'package:flutter/material.dart';

void main() {
  runApp(const DaftariApp());
}

class DaftariApp extends StatelessWidget {
  const DaftariApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Daftari',
      home: Scaffold(
        appBar: AppBar(title: const Text('Daftari')),
        body: const Center(child: Text('مرحباً بك في دفتري')),
      ),
    );
  }
}
