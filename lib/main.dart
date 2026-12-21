import 'package:flutter/material.dart';

import 'spike/spike_screen.dart';

void main() {
  runApp(const ReelsmithApp());
}

/// Temporary shell for 0.1.0: it opens straight into the REEL-3 video engine
/// check. The designed screens and the forge_ui theme arrive with REEL-6.
class ReelsmithApp extends StatelessWidget {
  const ReelsmithApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reelsmith',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E6A72)),
      ),
      home: const SpikeScreen(),
    );
  }
}
