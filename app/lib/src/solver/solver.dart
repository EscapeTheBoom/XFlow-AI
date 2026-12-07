/// Backtracking-Solver für 4x4 Farb-Sudoku mit 4 Farben.
///
/// Regeln: Jede Farbe genau einmal pro Zeile und Spalte; optional (Standard:
/// an) zusätzlich genau einmal pro 2x2-Box.
///
/// Reines Dart ohne Flutter-Abhängigkeit, damit es in Unit-Tests und später
/// in einem Isolate gleich läuft.
library;

const int size = 4;
const int box = 2;

/// Farbindex 0..3, `null` = leeres Feld. Die Zuordnung zu echten Farben
/// (Rot, Grün, …) passiert außerhalb des Solvers.
typedef Grid = List<List<int?>>;

/// Vollständig gefülltes Grid.
typedef SolvedGrid = List<List<int>>;

/// Ergebnis von [solve].
sealed class SolveResult {
  const SolveResult();
}

/// Genau eine Lösung.
final class Unique extends SolveResult {
  const Unique(this.solution);
  final SolvedGrid solution;
}

/// Mindestens zwei Lösungen; zwei verschiedene Beispiele werden mitgeliefert.
final class Multiple extends SolveResult {
  const Multiple(this.first, this.second);
  final SolvedGrid first;
  final SolvedGrid second;
}

/// Widerspruchsfreie Vorgaben, aber keine Lösung.
final class NoSolution extends SolveResult {
  const NoSolution();
}

/// Falsche Form, Wert außerhalb 0..3 oder doppelte Farbe in den Vorgaben.
final class Invalid extends SolveResult {
  const Invalid(this.reason);
  final String reason;
}

/// Prüft Form und Wertebereich. Liefert eine Fehlermeldung oder `null`.
String? validateShape(Grid grid) {
  throw UnimplementedError('not implemented');
}

/// Löst das Rätsel und erkennt, ob es keine, genau eine oder mehrere
/// Lösungen gibt.
SolveResult solve(Grid grid, {bool boxes = true}) {
  throw UnimplementedError('not implemented');
}

/// Zählt alle Lösungen (bis [limit]). Wirft [ArgumentError] bei falscher
/// Form; widersprüchliche Vorgaben ergeben 0.
int countSolutions(Grid grid, {bool boxes = true, int? limit}) {
  throw UnimplementedError('not implemented');
}

/// Prüft, ob ein vollständig gefülltes Grid alle Regeln erfüllt.
bool isValidSolution(Grid grid, {bool boxes = true}) {
  throw UnimplementedError('not implemented');
}
