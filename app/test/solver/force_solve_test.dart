import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/solver/solver.dart';

/// Prüft alle Regeln einer erzwungenen Lösung (GROK):
/// - Joker nur auf vorgegebenen (fotografierten) Feldern,
/// - alle anderen Vorgaben bleiben, die Lösung ist ein gültiges Sudoku,
/// - keine zwei Joker grenzen waagrecht/senkrecht aneinander,
/// - kein Nachbar eines Jokers hat dessen ursprüngliche Farbe.
void expectForcedValid(Grid given, ForcedSolution forced) {
  final sol = forced.solution;
  expect(isValidSolution(sol), isTrue, reason: 'Lösung ist kein Sudoku');
  for (final (r, c) in forced.jokers) {
    expect(given[r][c], isNotNull, reason: 'Joker ($r,$c) war leer');
  }
  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size; c++) {
      final g = given[r][c];
      if (g == null || forced.jokers.contains((r, c))) continue;
      expect(sol[r][c], g, reason: 'Vorgabe ($r,$c) verändert');
    }
  }
  for (final (r, c) in forced.jokers) {
    final original = given[r][c]!;
    for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      final (nr, nc) = (r + dr, c + dc);
      if (nr < 0 || nr >= size || nc < 0 || nc >= size) continue;
      expect(
        forced.jokers.contains((nr, nc)),
        isFalse,
        reason: 'Joker ($r,$c) und ($nr,$nc) grenzen aneinander',
      );
      expect(
        sol[nr][nc],
        isNot(original),
        reason: 'Nachbar ($nr,$nc) hat Originalfarbe von Joker ($r,$c)',
      );
    }
  }
}

const Grid _unique = [
  [0, null, null, 3],
  [null, 3, 0, null],
  [1, null, null, 2],
  [null, 2, 1, null],
];

void main() {
  test('lösbares Rätsel: keine Joker, normale Lösung', () {
    final forced = forceSolve(_unique)!;
    expect(forced.jokers, isEmpty);
    expect(forced.solution, (solve(_unique) as Unique).solution);
  });

  test('doppelte Farbe in einer Zeile: genau ein Joker', () {
    const given = [
      [0, null, 0, null],
      [null, null, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ];
    final forced = forceSolve(given)!;
    expect(forced.jokers, hasLength(1));
    expectForcedValid(given, forced);
  });

  test('widerspruchsfrei, aber unlösbar: ein Joker reicht', () {
    const given = [
      [0, null, 2, 3],
      [null, null, null, null],
      [null, 1, null, null],
      [null, null, null, null],
    ];
    expect(solve(given), isA<NoSolution>());
    final forced = forceSolve(given)!;
    expect(forced.jokers, hasLength(1));
    expectForcedValid(given, forced);
  });

  test('gleiche Farbe direkt nebeneinander: nicht erzwingbar', () {
    // Einer der beiden roten Steine muss Joker werden, aber der andere
    // grenzt dann mit der Originalfarbe Rot an ihn.
    const given = [
      [0, 0, null, null],
      [null, null, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ];
    expect(forceSolve(given), isNull);
  });

  test('Joker meidet Nachbarn mit seiner Originalfarbe', () {
    // Rot doppelt in Zeile 0. Wird (0,0) Joker, dürfte (1,0) nach Sudoku-
    // Regeln Rot sein, aber nicht nach der Nachbarregel.
    const given = [
      [0, null, null, 0],
      [null, null, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ];
    final forced = forceSolve(given)!;
    expect(forced.jokers, hasLength(1));
    expectForcedValid(given, forced);
  });

  test('mehrere Konflikte: so wenige Joker wie möglich', () {
    // Zwei unabhängige Doppelungen (Zeile 0 und Zeile 3) brauchen zwei Joker.
    const given = [
      [0, null, 0, null],
      [null, null, null, null],
      [null, null, null, null],
      [null, 1, null, 1],
    ];
    final forced = forceSolve(given)!;
    expect(forced.jokers, hasLength(2));
    expectForcedValid(given, forced);
  });

  test('unmöglich auch mit Jokern: null', () {
    // Ganze erste Zeile Rot: drei Joker in einer Viererzeile müssten
    // nebeneinanderliegen.
    const given = [
      [0, 0, 0, 0],
      [null, null, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ];
    expect(forceSolve(given), isNull);
  });

  test('falsche Form: null', () {
    expect(
      forceSolve(const [
        [0],
      ]),
      isNull,
    );
  });

  test('Zufallsrätsel: Ergebnis hält immer alle Regeln ein', () {
    final rng = Random(42);
    var forcedCount = 0;
    for (var i = 0; i < 300; i++) {
      final given = [
        for (var r = 0; r < size; r++)
          [
            for (var c = 0; c < size; c++)
              rng.nextInt(16) < 6 ? rng.nextInt(size) : null,
          ],
      ];
      final forced = forceSolve(given);
      if (forced == null) continue;
      if (forced.jokers.isNotEmpty) forcedCount++;
      expectForcedValid(given, forced);
      // Ohne Joker lösbar <=> normaler Solver findet eine Lösung.
      final plain = solve(given);
      expect(
        forced.jokers.isEmpty,
        plain is Unique || plain is Multiple,
        reason: '$given',
      );
    }
    expect(forcedCount, greaterThan(50));
  });
}
