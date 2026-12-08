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

  Widget _camera({required bool busy}) => Column(
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 72, 12, 0),
          child: ClipRRect(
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
      const SizedBox(height: 16),
      Text(
        Strings.aimHint.toUpperCase(),
        style: const TextStyle(
          color: AppTheme.muted,
          fontSize: 13,
          letterSpacing: 3,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        child: _RoundAction(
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
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
    child: Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.bone,
            fontSize: 30,
            letterSpacing: 6,
          ),
        ),
        const SizedBox(height: 8),
        const BrandStripe(width: 56, height: 3),
        const SizedBox(height: 28),
        Expanded(
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [_tray(board), ?badge],
            ),
          ),
        ),
        const SizedBox(height: 28),
        _retakeButton(),
      ],
    ),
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

  /// Leicht schräges Siegel über dem Brett.
  Widget _badge(Key key, String text, Color color, IconData icon) =>
      Transform.rotate(
        key: key,
        angle: -0.2,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 22, 8),
          decoration: BoxDecoration(
            color: AppTheme.ink.withValues(alpha: 0.92),
            border: Border.all(color: color, width: 3),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 24),
            ],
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
                  fontSize: 36,
                  height: 1.1,
                  letterSpacing: 4,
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
          const Icon(Icons.center_focus_weak, color: AppTheme.muted, size: 40),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.bone,
                fontSize: 22,
                height: 1.3,
                letterSpacing: 0.5,
              ),
            ),
          ),
          if (withRetake) ...[const SizedBox(height: 32), _retakeButton()],
        ],
      ),
    ),
  );

  /// KI-Symbol mit „+“: neues Foto für eine neue Auswertung.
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
