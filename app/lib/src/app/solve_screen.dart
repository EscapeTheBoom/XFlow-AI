import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'ai_model.dart';
import 'analysis.dart';
import 'app_theme.dart';
import 'board_view.dart';
import 'capture_state.dart';
import 'palette_memory.dart';
import 'photo_camera.dart';
import 'strings.dart';
import 'symbols.dart';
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
      backgroundColor: Colors.transparent,
      body: AppBackdrop(
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: switch (_state) {
                  Starting() => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  CameraUnavailable(:final denied) =>
                    denied
                        ? _symbol(AppSymbols.cameraDenied, Strings.cameraDenied)
                        : _symbol(
                            AppSymbols.cameraUnavailable,
                            Strings.cameraUnavailable,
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
              Positioned(top: 12, left: 12, child: _homeButton()),
            ],
          ),
        ),
      ),
    );
  }

  /// Zurück zum Startscreen (der unterste Eintrag im Navigator).
  Widget _homeButton() => IconButton(
    key: const Key('home'),
    tooltip: Strings.home,
    color: AppTheme.bone,
    style: IconButton.styleFrom(
      backgroundColor: AppTheme.ink.withValues(alpha: 0.6),
      fixedSize: const Size.square(48),
      side: const BorderSide(color: AppTheme.outline),
    ),
    onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
    icon: const Icon(Icons.home),
  );

  Widget _camera({required bool busy}) => _withAction(
    Padding(
      padding: const EdgeInsets.fromLTRB(12, 72, 12, 0),
      child: SizedBox.expand(
        key: const Key('camera-area'),
        // Oben und unten je 10 % kürzer als der verfügbare Platz.
        child: Center(
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: ClipRRect(
              key: const Key('camera-frame'),
              borderRadius: BorderRadius.circular(28),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppTheme.surface,
                    child: Center(child: widget.camera.preview()),
                  ),
                  const IgnorePointer(child: _Viewfinder()),
                  if (busy)
                    ColoredBox(color: AppTheme.ink.withValues(alpha: 0.45)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    _RoundAction(
      busy: busy,
      button: FloatingActionButton.large(
        key: const Key('shutter'),
        tooltip: Strings.shutter,
        backgroundColor: AppTheme.bone,
        foregroundColor: AppTheme.ink,
        elevation: 0,
        highlightElevation: 0,
        shape: const CircleBorder(),
        onPressed: _shoot,
      ),
    ),
  );

  /// Inhalt oben, runder Knopf unten – auf allen Screens an derselben Stelle.
  Widget _withAction(Widget content, Widget action) => Column(
    children: [
      Expanded(child: content),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: action,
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
      BoardView(given: given, solution: given, colors: _colors),
      badge: valid
          ? _badge(
              const Key('valid-badge'),
              full ? Strings.correct : Strings.solvable,
              Colors.green,
              full ? AppSymbols.correct : AppSymbols.solvable,
            )
          : _badge(
              const Key('invalid-badge'),
              Strings.invalid,
              Colors.red,
              AppSymbols.invalid,
            ),
    );
  }

  Widget _board(Widget board, {Widget? badge}) => _withAction(
    Padding(
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 0),
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [_tray(board), ?badge],
        ),
      ),
    ),
    _retakeButton(),
  );

  /// Dunkle Schale um das Brett, angelehnt an den Rahmen des echten Spiels.
  Widget _tray(Widget board) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF101215),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: AppTheme.outline),
      boxShadow: const [
        BoxShadow(
          color: Color(0x99000000),
          blurRadius: 40,
          offset: Offset(0, 18),
        ),
      ],
    ),
    child: board,
  );

  /// Großes Symbol als Siegel über dem Brett; [label] nur für Screenreader.
  Widget _badge(Key key, String label, Color color, IconData icon) => Container(
    key: key,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppTheme.ink,
      boxShadow: [
        BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 40),
        const BoxShadow(color: Color(0xAA000000), blurRadius: 12),
      ],
    ),
    child: Icon(icon, color: color, size: 128, semanticLabel: label),
  );

  Widget _error(Analysis analysis) => _withAction(switch (analysis) {
    BoardNotFound() => _symbol(AppSymbols.boardNotFound, Strings.boardNotFound),
    NoSolutionFound() => _symbol(AppSymbols.noSolution, Strings.noSolution),
    PhotoUnreadable() ||
    Solved() => _symbol(AppSymbols.photoUnreadable, Strings.photoUnreadable),
  }, _retakeButton());

  /// Großes Symbol statt Hinweistext; [label] nur für Screenreader.
  Widget _symbol(IconData icon, String label) => Center(
    child: Container(
      width: 260,
      height: 260,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.surface,
        border: Border.all(color: AppTheme.outline),
      ),
      child: Icon(icon, color: AppTheme.muted, size: 168, semanticLabel: label),
    ),
  );

  /// KI-Symbol: neues Foto für eine neue Auswertung.
  Widget _retakeButton() => _RoundAction(
    button: FloatingActionButton.large(
      key: const Key('retake'),
      heroTag: null,
      tooltip: Strings.retake,
      backgroundColor: AppTheme.bone,
      foregroundColor: AppTheme.ink,
      elevation: 0,
      highlightElevation: 0,
      shape: const CircleBorder(),
      onPressed: () => _dispatch(const Retake()),
      child: const Icon(Icons.auto_awesome),
    ),
  );
}

/// Runder Knopf in einem Ring, wie ein Kamera-Auslöser. Auslöser und
/// Neues-Foto-Knopf teilen Form und Größe. [busy] zeigt statt des Knopfes
/// einen drehenden Ring.
class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.button, this.busy = false});

  final Widget button;
  final bool busy;

  static const _size = 80.0;
  static const _ring = 3.0;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (busy)
          const CircularProgressIndicator(
            strokeWidth: _ring,
            color: AppTheme.bone,
          )
        else ...[
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.bone, width: _ring),
            ),
          ),
          Padding(padding: const EdgeInsets.all(_ring + 4), child: button),
        ],
      ],
    ),
  );
}

/// Vier Eckwinkel als Zielhilfe über der Kameravorschau.
class _Viewfinder extends StatelessWidget {
  const _Viewfinder();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide * 0.78;
      return Center(
        child: SizedBox.square(
          dimension: side,
          child: const CustomPaint(painter: _CornerPainter()),
        ),
      );
    },
  );
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.bone.withValues(alpha: 0.85)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final l = size.shortestSide * 0.12;
    final w = size.width, h = size.height;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (w, 0.0, -1.0, 1.0),
      (0.0, h, 1.0, -1.0),
      (w, h, -1.0, -1.0),
    ]) {
      canvas
        ..drawLine(Offset(x, y), Offset(x + dx * l, y), paint)
        ..drawLine(Offset(x, y), Offset(x, y + dy * l), paint);
    }
  }

  @override
  bool shouldRepaint(_CornerPainter oldDelegate) => false;
}
