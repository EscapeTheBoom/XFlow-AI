import 'package:flutter/material.dart';

import 'src/app/analysis.dart';
import 'src/app/device_camera.dart';
import 'src/app/palette_memory.dart';
import 'src/app/photo_camera.dart';
import 'src/app/solve_screen.dart';
import 'src/app/strings.dart';

void main() {
  runApp(
    XFlowApp(
      camera: DeviceCamera(),
      analyze: analyzeInBackground,
      paletteStore: SharedPrefsPaletteStore(),
    ),
  );
}

class XFlowApp extends StatelessWidget {
  const XFlowApp({
    super.key,
    required this.camera,
    required this.analyze,
    required this.paletteStore,
  });

  final PhotoCamera camera;
  final Analyzer analyze;
  final PaletteStore paletteStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Strings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF28C8E6),
          brightness: Brightness.dark,
        ),
      ),
      home: SolveScreen(
        camera: camera,
        analyze: analyze,
        paletteStore: paletteStore,
      ),
    );
  }
}
