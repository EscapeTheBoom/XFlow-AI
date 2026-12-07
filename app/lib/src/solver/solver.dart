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

const int _all = (1 << size) - 1;

int _boxIndex(int r, int c) => (r ~/ box) * (size ~/ box) + (c ~/ box);

int _popcount(int x) {
  var n = 0;
  while (x != 0) {
    x &= x - 1;
    n++;
  }
  return n;
}

/// Prüft Form und Wertebereich. Liefert eine Fehlermeldung oder `null`.
String? validateShape(Grid grid) {
  if (grid.length != size) return 'Grid muss $size Zeilen haben';
  for (var r = 0; r < size; r++) {
    final row = grid[r];
    if (row.length != size) return 'Zeile $r muss $size Felder haben';
    for (var c = 0; c < size; c++) {
      final v = row[c];
      if (v == null) continue;
      if (v < 0 || v >= size) return 'Ungültiger Wert $v in ($r,$c)';
    }
  }
  return null;
}

/// Ergebnis der Suche: Lösungen oder ein Widerspruch in den Vorgaben.
typedef _SearchResult = ({List<SolvedGrid> solutions, String? conflict});

/// Sammelt Lösungen bis [limit]. Bitmasken je Zeile/Spalte/Box, Feldwahl
/// nach MRV (wenigste Kandidaten zuerst). Erwartet eine geprüfte Form.
_SearchResult _search(Grid grid, bool boxes, int? limit) {
  final rowMask = List<int>.filled(size, 0);
  final colMask = List<int>.filled(size, 0);
  final boxMask = List<int>.filled(size, 0);
  final work = [for (final row in grid) List<int?>.of(row)];
  final empties = <(int, int)>[];

  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size; c++) {
      final v = work[r][c];
      if (v == null) {
        empties.add((r, c));
        continue;
      }
      final bit = 1 << v;
      final b = _boxIndex(r, c);
      String? conflict;
      if (rowMask[r] & bit != 0) {
        conflict = 'Farbe $v doppelt in Zeile $r';
      } else if (colMask[c] & bit != 0) {
        conflict = 'Farbe $v doppelt in Spalte $c';
      } else if (boxes && boxMask[b] & bit != 0) {
        conflict = 'Farbe $v doppelt in Box $b';
      }
      if (conflict != null) return (solutions: const [], conflict: conflict);
      rowMask[r] |= bit;
      colMask[c] |= bit;
      boxMask[b] |= bit;
    }
  }

  final solutions = <SolvedGrid>[];
  int candidates(int r, int c) =>
      _all &
      ~(rowMask[r] | colMask[c] | (boxes ? boxMask[_boxIndex(r, c)] : 0));

  // Liefert true, sobald das Limit erreicht ist (Abbruch).
  bool recurse(int remaining) {
    if (remaining == 0) {
      solutions.add([
        for (final row in work) [for (final v in row) v!],
      ]);
      return limit != null && solutions.length >= limit;
    }
    // MRV: leeres Feld mit den wenigsten Kandidaten ans Ende holen.
    var best = -1;
    var bestCount = size + 1;
    for (var i = 0; i < remaining; i++) {
      final (r, c) = empties[i];
      final n = _popcount(candidates(r, c));
      if (n < bestCount) {
        best = i;
        bestCount = n;
        if (n == 0) return false;
      }
    }
    final tmp = empties[best];
    empties[best] = empties[remaining - 1];
    empties[remaining - 1] = tmp;

    final (r, c) = empties[remaining - 1];
    final b = _boxIndex(r, c);
    var cand = candidates(r, c);
    while (cand != 0) {
      final bit = cand & -cand;
      cand ^= bit;
      work[r][c] = bit.bitLength - 1;
      rowMask[r] |= bit;
      colMask[c] |= bit;
      boxMask[b] |= bit;
      final stop = recurse(remaining - 1);
      rowMask[r] ^= bit;
      colMask[c] ^= bit;
      boxMask[b] ^= bit;
      work[r][c] = null;
      if (stop) return true;
    }
    return false;
  }

  recurse(empties.length);
  return (solutions: solutions, conflict: null);
}

/// Löst das Rätsel und erkennt, ob es keine, genau eine oder mehrere
/// Lösungen gibt.
SolveResult solve(Grid grid, {bool boxes = true}) {
  final shapeError = validateShape(grid);
  if (shapeError != null) return Invalid(shapeError);
  final res = _search(grid, boxes, 2);
  if (res.conflict != null) return Invalid(res.conflict!);
  return switch (res.solutions) {
    [] => const NoSolution(),
    [final only] => Unique(only),
    [final a, final b, ...] => Multiple(a, b),
  };
}

/// Zählt alle Lösungen (bis [limit]). Wirft [ArgumentError] bei falscher
/// Form; widersprüchliche Vorgaben ergeben 0.
int countSolutions(Grid grid, {bool boxes = true, int? limit}) {
  final shapeError = validateShape(grid);
  if (shapeError != null) throw ArgumentError(shapeError);
  final res = _search(grid, boxes, limit);
  return res.conflict != null ? 0 : res.solutions.length;
}

/// Prüft, ob ein vollständig gefülltes Grid alle Regeln erfüllt.
bool isValidSolution(Grid grid, {bool boxes = true}) {
  if (validateShape(grid) != null) return false;
  if (grid.any((row) => row.contains(null))) return false;
  return countSolutions(grid, boxes: boxes, limit: 1) == 1;
}
