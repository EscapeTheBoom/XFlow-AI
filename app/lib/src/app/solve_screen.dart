import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'analysis.dart';
import 'board_view.dart';
import 'capture_state.dart';
import 'palette_memory.dart';
import 'photo_camera.dart';
import 'strings.dart';
import '../vision/color.dart' show RgbColor;

typedef Analyzer = Future<Analysis> Function(Uint8List photo);

/// Einziger Bildschirm: Vorschau, Auslöser, Lösung oder Fehler.
class SolveScreen extends StatefulWidget {
  const SolveScreen({
    super.key,
    required this.camera,
    required this.analyze,
    required this.paletteStore,
    this.clock = DateTime.now,
  });

  final PhotoCamera camera;
  final Analyzer analyze;

  /// Farben des letzten Scans (für Farben, die auf dem Brett fehlen).
  final PaletteStore paletteStore;
  final DateTime Function() clock;

  @override
  State<SolveScreen> createState() => _SolveScreenState();
}

class _SolveScreenState extends State<SolveScreen> {
  CaptureState _state = const Starting();

  /// Anzeigefarben der aktuellen Lösung (vier Einträge, `null` = unbekannt).
  List<RgbColor?> _colors = const [];

  void _dispatch(CaptureAction action) {
    if (!mounted) return;
    setState(() => _state = reduce(_state, action));
  }

  @override
  void initState() {
    super.initState();
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      await widget.camera.start();
      _dispatch(const CameraStarted());
    } on CameraStartException catch (e) {
      _dispatch(CameraFailed(denied: e.denied));
    } on Object {
      _dispatch(const CameraFailed(denied: false));
    }
  }

  Future<void> _shoot() async {
    if (_state is! Live) return;
    _dispatch(const ShutterPressed());
    Analysis analysis;
    try {
      final photo = await widget.camera.capture();
      analysis = await widget.analyze(photo);
      if (analysis is Solved) _colors = await _rememberColors(analysis);
    } on Object {
      analysis = const PhotoUnreadable();
    }
    _dispatch(AnalysisDone(analysis));
  }

  /// Ergänzt fehlende Farben aus dem letzten Scan von heute und merkt sich
  /// das Ergebnis für den nächsten Scan. Ein Fehler beim Speichern stört die
  /// Anzeige nicht.
  Future<List<RgbColor?>> _rememberColors(Solved solved) async {
    final now = widget.clock();
    List<RgbColor?>? previous;
    try {
      previous = await widget.paletteStore.loadForDay(now);
    } on Object {
      previous = null;
    }
    final colors = completePalette(solved.palette, previous);
    try {
      await widget.paletteStore.save(colors, now);
    } on Object {
      // Ohne Gedächtnis geht es auch.
    }
    return colors;
  }

  @override
  void dispose() {
    widget.camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: switch (_state) {
                Starting() => const Center(child: CircularProgressIndicator()),
                CameraUnavailable(:final denied) => _message(
                  denied ? Strings.cameraDenied : Strings.cameraUnavailable,
                ),
                Live() => _camera(busy: false),
                Busy() => _camera(busy: true),
                ShowingResult(analysis: final Solved solved) => _solution(
                  solved,
                ),
                ShowingResult(:final analysis) => _error(analysis),
              },
            ),
            Positioned(top: 4, left: 4, child: _homeButton()),
          ],
        ),
      ),
    );
  }

  /// Zurück zum Startscreen (der unterste Eintrag im Navigator).
  Widget _homeButton() => IconButton(
    key: const Key('home'),
    tooltip: Strings.home,
    color: Colors.white,
    style: IconButton.styleFrom(backgroundColor: Colors.black54),
    onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
    icon: const Icon(Icons.home),
  );

  /// Gleiche Form und Größe für Auslöser und Neues-Foto-Knopf.
  static const _roundButtonSize = 76.0;

  Widget _camera({required bool busy}) => Column(
    children: [
      Expanded(child: Center(child: widget.camera.preview())),
      Padding(
        padding: const EdgeInsets.all(24),
        child: SizedBox.square(
          dimension: _roundButtonSize,
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : FloatingActionButton.large(
                  key: const Key('shutter'),
                  tooltip: Strings.shutter,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  shape: const CircleBorder(),
                  onPressed: _shoot,
                  child: const Icon(Icons.camera_alt),
                ),
        ),
      ),
    ],
  );

  Widget _solution(Solved solved) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Text(
          Strings.solution,
          style: TextStyle(color: Colors.white, fontSize: 24),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: Center(
            child: BoardView(
              given: solved.given,
              solution: solved.solution,
              colors: _colors,
            ),
          ),
        ),
        const SizedBox(height: 24),
        _retakeButton(),
      ],
    ),
  );

  Widget _error(Analysis analysis) => _message(switch (analysis) {
    BoardNotFound() => Strings.boardNotFound,
    NoSolutionFound() => Strings.noSolution,
    PhotoUnreadable() || Solved() => Strings.photoUnreadable,
  }, withRetake: true);

  Widget _message(String text, {bool withRetake = false}) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
          if (withRetake) ...[const SizedBox(height: 24), _retakeButton()],
        ],
      ),
    ),
  );

  /// KI-Symbol mit „+“: neues Foto für eine neue Auswertung.
  Widget _retakeButton() => SizedBox.square(
    dimension: _roundButtonSize,
    child: FloatingActionButton.large(
      key: const Key('retake'),
      heroTag: null,
      tooltip: Strings.retake,
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      shape: const CircleBorder(),
      onPressed: () => _dispatch(const Retake()),
      child: const Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.auto_awesome),
          Positioned(
            right: -10,
            bottom: -8,
            child: Icon(Icons.add, size: 20, weight: 700),
          ),
        ],
      ),
    ),
  );
}
