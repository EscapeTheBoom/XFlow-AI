/// Foto -> Erkennung -> Solver: das Ergebnis, das die Oberfläche anzeigt.
///
/// Reines Dart ohne Flutter, damit es in einem Isolate laufen kann.
library;

import 'dart:isolate';
import 'dart:typed_data';

import '../solver/solver.dart';
import '../vision/board_reader.dart';
import '../vision/color.dart';
import '../vision/rgb_image.dart';

/// Ergebnis der Auswertung eines Fotos.
sealed class Analysis {
  const Analysis();
}

/// Rätsel erkannt und gelöst. Bei mehreren Lösungen die erste gefundene.
final class Solved extends Analysis {
  const Solved({
    required this.given,
    required this.solution,
    required this.palette,
  });

  /// Erkannte Vorgaben (Farbindex oder `null` für leer).
  final Grid given;

  /// Vollständige Lösung.
  final SolvedGrid solution;

  /// Erkannte Steinfarben (Index = Farbwert); kann weniger als vier haben,
  /// wenn eine Farbe auf dem Brett nicht vorkommt.
  final List<RgbColor> palette;
}

/// Die Daten sind kein lesbares Bild (oder die Aufnahme schlug fehl).
final class PhotoUnreadable extends Analysis {
  const PhotoUnreadable();
}

/// Kein Spielfeld-Rahmen im Foto gefunden.
final class BoardNotFound extends Analysis {
  const BoardNotFound();
}

/// Brett erkannt, aber die Vorgaben haben keine Lösung (oder widersprechen
/// sich, meist wegen einer falsch erkannten Farbe).
///
/// Was angezeigt wird, hängt von der KI-Wahl ab: OPUS zeigt die Vorgaben
/// mit UNGÜLTIG, GROK die erzwungene Lösung [forced].
final class NoSolutionFound extends Analysis {
  const NoSolutionFound({this.given, this.palette = const [], this.forced});

  /// Erkannte Vorgaben; `null`, wenn kein Brett vorliegt (nur Hinweistext).
  final Grid? given;

  /// Erkannte Steinfarben wie bei [Solved.palette].
  final List<RgbColor> palette;

  /// Lösung mit möglichst wenigen Jokern; `null`, wenn nicht erzwingbar.
  final ForcedSolution? forced;
}

/// Wertet ein Foto (JPEG/PNG-Bytes) aus.
Analysis analyzePhoto(Uint8List bytes) {
  final image = decodeRgbImage(bytes);
  if (image == null) return const PhotoUnreadable();
  final reading = readBoard(image);
  if (reading == null) return const BoardNotFound();
  final given = reading.toGrid();
  final palette = reading.palette;
  return switch (solve(given)) {
    Unique(:final solution) => Solved(
      given: given,
      solution: solution,
      palette: palette,
    ),
    Multiple(:final first) => Solved(
      given: given,
      solution: first,
      palette: palette,
    ),
    NoSolution() || Invalid() => NoSolutionFound(
      given: given,
      palette: palette,
      forced: forceSolve(given),
    ),
  };
}

/// Läuft die App im Browser? Dort gibt es keine Isolates.
const isWeb = bool.fromEnvironment('dart.library.js_interop');

/// Führt [task] in einem eigenen Isolate aus, damit die Oberfläche flüssig
/// bleibt. Im Browser ([onWeb]) direkt, weil `Isolate.run` dort fehlt.
Future<T> runInBackground<T>(T Function() task, {bool onWeb = isWeb}) async =>
    onWeb ? task() : Isolate.run(task);

/// [analyzePhoto] im Hintergrund (siehe [runInBackground]).
Future<Analysis> analyzeInBackground(Uint8List bytes) =>
    runInBackground(() => analyzePhoto(bytes));
