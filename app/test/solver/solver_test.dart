import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/solver/solver.dart';

const int? _ = null;

const SolvedGrid _solved = [
  [0, 1, 2, 3],
  [2, 3, 0, 1],
  [1, 0, 3, 2],
  [3, 2, 1, 0],
];

/// Rätsel mit 5 Vorgaben: mit Box-Regel eindeutig, ohne mehrdeutig.
Grid _fiveGivens() => [
  [_, _, _, 3],
  [_, _, 0, _],
  [_, 0, _, _],
  [_, 2, 1, _],
];

Grid _empty() => List.generate(size, (_) => List<int?>.filled(size, null));

Grid _copy(List<List<int?>> g) => [for (final row in g) List<int?>.of(row)];

/// Prüft die Grundregeln unabhängig vom Solver.
void _checkRules(SolvedGrid g, {bool boxes = true}) {
  final groups = <List<int>>[];
  for (var i = 0; i < size; i++) {
    groups.add(g[i]);
    groups.add([for (final row in g) row[i]]);
  }
  if (boxes) {
    for (final br in [0, 2]) {
      for (final bc in [0, 2]) {
        groups.add([
          g[br][bc],
          g[br][bc + 1],
          g[br + 1][bc],
          g[br + 1][bc + 1],
        ]);
      }
    }
  }
  for (final grp in groups) {
    expect([...grp]..sort(), [0, 1, 2, 3]);
  }
}

void _givensKept(Grid puzzle, SolvedGrid sol) {
  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size; c++) {
      if (puzzle[r][c] != null) expect(sol[r][c], puzzle[r][c]);
    }
  }
}

void main() {
  group('solve – eindeutige Rätsel', () {
    test('löst ein eindeutiges Rätsel mit nur 5 Vorgaben und behält sie', () {
      final puzzle = _fiveGivens();
      final res = solve(puzzle);
      expect(res, isA<Unique>());
      final sol = (res as Unique).solution;
      _checkRules(sol);
      _givensKept(puzzle, sol);
    });

    test('gibt ein vollständiges gültiges Grid unverändert zurück', () {
      final res = solve(_copy(_solved));
      expect(res, isA<Unique>());
      expect((res as Unique).solution, _solved);
    });

    test('löst ein Rätsel mit nur einem fehlenden Feld', () {
      final puzzle = _copy(_solved)..[2][2] = null;
      final res = solve(puzzle);
      expect(res, isA<Unique>());
      expect((res as Unique).solution[2][2], 3);
    });

    test('verändert das Eingabe-Grid nicht', () {
      final puzzle = _fiveGivens();
      solve(puzzle);
      expect(puzzle, _fiveGivens());
    });

    test('Lösung ist eine eigene Kopie, nicht das Eingabe-Grid', () {
      final puzzle = _copy(_solved);
      final sol = (solve(puzzle) as Unique).solution;
      sol[0][0] = 3;
      expect(puzzle[0][0], 0);
    });
  });

  group('solve – Mehrdeutigkeit', () {
    test(
      'leeres Grid ist mehrdeutig, liefert zwei verschiedene gültige Lösungen',
      () {
        final res = solve(_empty());
        expect(res, isA<Multiple>());
        final m = res as Multiple;
        _checkRules(m.first);
        _checkRules(m.second);
        expect(m.first, isNot(equals(m.second)));
      },
    );

    test(
      'erkennt mehrdeutige Rätsel mit vielen Vorgaben (tauschbares Rechteck)',
      () {
        // 12 Vorgaben, aber Farben 0/2 in Zeilen 0,1 × Spalten 0,2 sind vertauschbar.
        final puzzle = _copy(_solved)
          ..[0][0] = null
          ..[0][2] = null
          ..[1][0] = null
          ..[1][2] = null;
        final res = solve(puzzle);
        expect(res, isA<Multiple>());
        final m = res as Multiple;
        for (final s in [m.first, m.second]) {
          _checkRules(s);
          _givensKept(puzzle, s);
        }
        expect(countSolutions(puzzle), 2);
      },
    );

    test('findet genau 288 Lösungen im leeren 4x4 mit Boxen', () {
      expect(countSolutions(_empty()), 288);
    });

    test('findet genau 576 lateinische Quadrate ohne Box-Regel', () {
      expect(countSolutions(_empty(), boxes: false), 576);
    });

    test('limit begrenzt die Zählung', () {
      expect(countSolutions(_empty(), limit: 5), 5);
    });

    test('Box-Regel macht ein sonst mehrdeutiges Rätsel eindeutig', () {
      expect(solve(_fiveGivens(), boxes: true), isA<Unique>());
      expect(solve(_fiveGivens(), boxes: false), isA<Multiple>());
    });

    test('ohne Box-Regel gelten Lösungen als lateinische Quadrate', () {
      final m = solve(_fiveGivens(), boxes: false) as Multiple;
      _checkRules(m.first, boxes: false);
      _checkRules(m.second, boxes: false);
      _givensKept(_fiveGivens(), m.first);
      _givensKept(_fiveGivens(), m.second);
    });
  });

  group('solve – unlösbar und ungültig', () {
    test('meldet widersprüchliche Vorgaben in einer Zeile als invalid', () {
      final res = solve([
        [0, 0, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ]);
      expect(res, isA<Invalid>());
      expect((res as Invalid).reason, contains('Zeile 0'));
    });

    test('meldet Konflikt in einer Spalte als invalid', () {
      final res = solve([
        [1, _, _, _],
        [_, _, _, _],
        [1, _, _, _],
        [_, _, _, _],
      ]);
      expect(res, isA<Invalid>());
      expect((res as Invalid).reason, contains('Spalte 0'));
    });

    test('meldet Box-Konflikt nur mit Box-Regel', () {
      Grid g() => [
        [2, _, _, _],
        [_, 2, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ];
      final res = solve(g());
      expect(res, isA<Invalid>());
      expect((res as Invalid).reason, contains('Box 0'));
      expect(solve(g(), boxes: false), isA<Multiple>());
    });

    test('erkennt widerspruchsfreie, aber unlösbare Rätsel', () {
      // Feld (0,0) hat keinen Kandidaten: Zeile hat 1,2 – Spalte hat 3 – Box hat 0.
      final res = solve([
        [_, 1, 2, _],
        [_, 0, _, _],
        [3, _, _, _],
        [_, _, _, _],
      ]);
      expect(res, isA<NoSolution>());
    });

    final badShapes = <String, Grid Function()>{
      'zu wenige Zeilen': () => [
        [0, 1, 2, 3],
      ],
      'zu viele Zeilen': () => [..._empty(), List<int?>.filled(4, null)],
      'zu kurze Zeile': () => [
        [0, 1, 2],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ],
      'Farbe außerhalb 0..3': () => [
        [4, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ],
      'negative Farbe': () => [
        [-1, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
        [_, _, _, _],
      ],
    };
    badShapes.forEach((name, build) {
      test('lehnt ungültige Form ab: $name', () {
        final grid = build();
        expect(validateShape(grid), isNotNull);
        expect(solve(grid), isA<Invalid>());
        expect(() => countSolutions(grid), throwsArgumentError);
        expect(isValidSolution(grid), isFalse);
      });
    });

    test('validateShape akzeptiert korrekte Form', () {
      expect(validateShape(_fiveGivens()), isNull);
    });
  });

  group('isValidSolution', () {
    test('akzeptiert gültige Lösung', () {
      expect(isValidSolution(_copy(_solved)), isTrue);
    });

    test('lehnt unvollständiges Grid ab', () {
      expect(isValidSolution(_copy(_solved)..[0][0] = null), isFalse);
    });

    test('lehnt Grid mit Konflikt ab', () {
      expect(isValidSolution(_copy(_solved)..[0][0] = 1), isFalse);
    });

    test('Box-Verletzung zählt nur mit Box-Regel', () {
      // Lateinisches Quadrat, aber Box 0 enthält 0,1 doppelt.
      final latin = <List<int?>>[
        [0, 1, 2, 3],
        [1, 0, 3, 2],
        [2, 3, 0, 1],
        [3, 2, 1, 0],
      ];
      expect(isValidSolution(latin), isFalse);
      expect(isValidSolution(latin, boxes: false), isTrue);
    });
  });

  group('Konsistenz über alle Lösungen', () {
    test(
      'jede Lösung mit genau einem entfernten Feld ist eindeutig lösbar',
      () {
        for (var r = 0; r < size; r++) {
          for (var c = 0; c < size; c++) {
            final res = solve(_copy(_solved)..[r][c] = null);
            expect(res, isA<Unique>(), reason: 'Feld ($r,$c)');
            expect((res as Unique).solution, _solved);
          }
        }
      },
    );
  });
}
