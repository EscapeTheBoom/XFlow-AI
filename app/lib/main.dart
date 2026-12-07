import 'package:flutter/material.dart';

import 'src/app/ai_model.dart';
import 'src/app/analysis.dart';
import 'src/app/app_header.dart';
import 'src/app/device_camera.dart';
import 'src/app/palette_memory.dart';
import 'src/app/photo_camera.dart';
import 'src/app/solve_screen.dart';
import 'src/app/start_screen.dart';
import 'src/app/strings.dart';

void main() {
  runApp(
    XFlowApp(
      camera: DeviceCamera(),
      analyze: analyzeInBackground,
      modelSelection: ModelSelection(SharedPrefsModelStore()),
      paletteStore: SharedPrefsPaletteStore(),
    ),
  );
}

class XFlowApp extends StatefulWidget {
  const XFlowApp({
    super.key,
    required this.camera,
    required this.analyze,
    required this.modelSelection,
    required this.paletteStore,
    this.now = DateTime.now,
  });

  final PhotoCamera camera;
  final Analyzer analyze;
  final ModelSelection modelSelection;
  final PaletteStore paletteStore;

  /// Uhr für das OPUS-Passwort (in Tests fest).
  final DateTime Function() now;

  @override
  State<XFlowApp> createState() => _XFlowAppState();
}

class _XFlowAppState extends State<XFlowApp> {
  @override
  void initState() {
    super.initState();
    widget.modelSelection.load();
  }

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
      builder: (context, child) => ModelScope(
        selection: widget.modelSelection,
        child: WithAppHeader(child: child!),
      ),
      home: Builder(
        builder: (context) => StartScreen(
          now: widget.now,
          onChosen: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SolveScreen(
                camera: widget.camera,
                analyze: widget.analyze,
                paletteStore: widget.paletteStore,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
