import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'src/app/ai_model.dart';
import 'src/app/analysis.dart';
import 'src/app/app_header.dart';
import 'src/app/app_theme.dart';
import 'src/app/device_camera.dart';
import 'src/app/palette_memory.dart';
import 'src/app/photo_camera.dart';
import 'src/app/solve_screen.dart';
import 'src/app/start_screen.dart';
import 'src/app/strings.dart';

/// Die App läuft nur im Hochformat.
Future<void> lockPortrait() =>
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  lockPortrait();
  AppTheme.registerFontLicense();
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
    this.openUrl = _openInBrowser,
    this.animateStripe = true,
  });

  /// Farblinie im Header laufen lassen (in Tests meist aus).
  final bool animateStripe;

  final PhotoCamera camera;
  final Analyzer analyze;
  final ModelSelection modelSelection;
  final PaletteStore paletteStore;

  /// Uhr für das OPUS-Passwort (in Tests fest).
  final DateTime Function() now;

  /// Öffnet einen Link (Footer); in Tests ersetzt.
  final Future<void> Function(Uri) openUrl;

  static Future<void> _openInBrowser(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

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
      theme: AppTheme.dark(),
      builder: (context, child) => ModelScope(
        selection: widget.modelSelection,
        child: WithAppHeader(
          animateStripe: widget.animateStripe,
          child: child!,
        ),
      ),
      home: Builder(
        builder: (context) => StartScreen(
          now: widget.now,
          openUrl: widget.openUrl,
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
