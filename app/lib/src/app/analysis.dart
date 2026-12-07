/// Foto -> Erkennung -> Solver: das Ergebnis, das die Oberfläche anzeigt.
///
/// Reines Dart ohne Flutter, damit es in einem Isolate laufen kann.
library;

import 'dart:isolate';
import 'dart:typed_data';

import '../solver/solver.dart';
import '../vision/board_reader.dart';
import '../vision/rgb_image.dart';

/// Ergebnis der Auswertung eines Fotos.
sealed class Analysis {
  const Analysis();
}

/// Rätsel erkannt und gelöst. Bei mehreren Lösungen die erste gefundene.
final class Solved extends Analysis {
  const Solved({required this.given, required this.solution});

  /// Erkannte Vorgaben (Farbindex oder `null` für leer).
  final Grid given;

  /// Vollständige Lösung.
  final SolvedGrid solution;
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
final class NoSolutionFound extends Analysis {
  const NoSolutionFound();
}

/// Wertet ein Foto (JPEG/PNG-Bytes) aus.
Analysis analyzePhoto(Uint8List bytes) {
  final image = decodeRgbImage(bytes);
  if (image == null) return const PhotoUnreadable();
  final reading = readBoard(image);
  if (reading == null) return const BoardNotFound();
  final given = reading.toGrid();
  return switch (solve(given)) {
    Unique(:final solution) => Solved(given: given, solution: solution),
    Multiple(:final first) => Solved(given: given, solution: first),
    NoSolution() || Invalid() => const NoSolutionFound(),
  };
}

/// [analyzePhoto] in einem eigenen Isolate, damit die Oberfläche flüssig bleibt.
Future<Analysis> analyzeInBackground(Uint8List bytes) =>
    Isolate.run(() => analyzePhoto(bytes));
