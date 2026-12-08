import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'ai_model.dart';
import 'analysis.dart';
import 'board_view.dart';
import 'capture_state.dart';
import 'palette_memory.dart';
import 'photo_camera.dart';
import 'strings.dart';
import '../solver/solver.dart' show Grid;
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
      final palette = switch (analysis) {
        Solved(:final palette) => palette,
        NoSolutionFound(:final palette, given: _?) => palette,
        _ => null,
      };
      if (palette != null) _colors = await _rememberColors(palette);
    } on Object {
      analysis = const PhotoUnreadable();
    }
    _dispatch(AnalysisDone(analysis));
  }

  /// Ergänzt fehlende Farben aus dem letzten Scan von heute und merkt sich
  /// das Ergebnis für den nächsten Scan. Ein Fehler beim Speichern stört die
  /// Anzeige nicht.
  Future<List<RgbColor?>> _rememberColors(List<RgbColor> palette) async {
    final now = widget.clock();
    List<RgbColor?>? previous;
    try {
      previous = await widget.paletteStore.loadForDay(now);
    } on Object {
      previous = null;
    }
    final colors = completePalette(palette, previous);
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
                ShowingResult(analysis: final Solved solved)
                    when _model(context) == AiModel.grok =>
                  _solution(solved.given, solved.solution),
                ShowingResult(analysis: final Solved solved) => _verdict(
                  solved.given,
                  valid: true,
                ),
                ShowingResult(
                  analysis: NoSolutionFound(:final given?, :final forced),
                )
                    when forced != null && _model(context) == AiModel.grok =>
                  _solution(given, forced.solution, jokers: forced.jokers),
                ShowingResult(analysis: NoSolutionFound(:final given?)) =>
                  _verdict(given, valid: false),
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

  /// Gewählte KI; ohne Wahl streng wie OPUS.
  AiModel _model(BuildContext context) =>
      ModelScope.maybeOf(context)?.value ?? AiModel.opus;

  /// GROK: Lösung, fotografierte Felder abgedunkelt.
  Widget _solution(
    Grid given,
    Grid solution, {
    Set<(int, int)> jokers = const {},
  }) => _board(
    Strings.solution,
    BoardView(
      given: given,
      solution: solution,
      colors: _colors,
      jokers: jokers,
      darkenGiven: true,
    ),
  );

  /// OPUS (und GROK, wenn nichts erzwingbar ist): nur die Vorgaben, leere
  /// Felder schwarz, darüber das Urteil. [valid] heißt lösbar bzw. bei
  /// vollem Brett korrekt.
  Widget _verdict(Grid given, {required bool valid}) {
    final full = given.every((row) => row.every((v) => v != null));
    return _board(
      Strings.result,
      BoardView(given: given, solution: given, colors: _colors),
      badge: valid
          ? _badge(
              const Key('valid-badge'),
              full ? Strings.correct : Strings.solvable,
              Colors.green,
              Icons.check_circle,
            )
          : _badge(
              const Key('invalid-badge'),
              Strings.invalid,
              Colors.red,
              Icons.block,
            ),
    );
  }

  Widget _board(String title, Widget board, {Widget? badge}) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 24)),
        const SizedBox(height: 24),
        Expanded(
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [board, ?badge],
            ),
          ),
        ),
        const SizedBox(height: 24),
        _retakeButton(),
      ],
    ),
  );

  /// Leicht schräges Siegel über dem Brett.
  Widget _badge(Key key, String text, Color color, IconData icon) =>
      Transform.rotate(
        key: key,
        angle: -0.2,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black87,
            border: Border.all(color: color, width: 4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 36),
              const SizedBox(width: 10),
              Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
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
