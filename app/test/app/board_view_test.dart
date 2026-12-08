import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/board_view.dart';
import 'package:xflow_ai/src/app/joker_color.dart';

const _given = [
  [0, null, null, 3],
  [null, 3, 0, null],
  [1, null, null, 2],
  [null, 2, 1, null],
];
const _solution = [
  [0, 1, 2, 3],
  [2, 3, 0, 1],
  [1, 0, 3, 2],
  [3, 2, 1, 0],
];

const _colors = [(210, 25, 25), (250, 140, 15), (165, 225, 25), (40, 200, 230)];

Future<void> _pump(
  WidgetTester tester, {
  List<(int, int, int)?> colors = _colors,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: BoardView(given: _given, solution: _solution, colors: colors),
    ),
  ),
);

void main() {
  testWidgets('jede Zelle in der Farbe der Lösung', (tester) async {
    await _pump(tester);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final cell = tester.widget<Container>(find.byKey(Key('cell-$r-$c')));
        final deco = cell.decoration! as BoxDecoration;
        final (red, green, blue) = _colors[_solution[r][c]];
        expect(
          deco.color,
          Color.fromARGB(255, red, green, blue),
          reason: 'Zelle ($r,$c)',
        );
        expect(find.byKey(Key('unknown-$r-$c')), findsNothing);
      }
    }
  });

  testWidgets('unbekannte Farbe: weiß mit grauem Fragezeichen', (tester) async {
    await _pump(tester, colors: [..._colors.take(3), null]);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final unknown = find.byKey(Key('unknown-$r-$c'));
        if (_solution[r][c] != 3) {
          expect(unknown, findsNothing);
          continue;
        }
        final cell = tester.widget<Container>(find.byKey(Key('cell-$r-$c')));
        expect((cell.decoration! as BoxDecoration).color, Colors.white);
        expect(unknown, findsOneWidget);
        final text = tester.widget<Text>(unknown);
        expect(text.data, '?');
        expect(text.style!.color, Colors.grey);
      }
    }
  });

  testWidgets('nur Vorgaben sind markiert', (tester) async {
    await _pump(tester);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        expect(
          find.byKey(Key('given-$r-$c')),
          _given[r][c] == null ? findsNothing : findsOneWidget,
          reason: 'Zelle ($r,$c)',
        );
      }
    }
  });

  testWidgets('passt in einen schmalen Bildschirm', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(BoardView)).width,
      lessThanOrEqualTo(320),
    );
  });

  Color colorOf(WidgetTester tester, int r, int c) =>
      (tester.widget<Container>(find.byKey(Key('cell-$r-$c'))).decoration!
              as BoxDecoration)
          .color!;

  testWidgets('ohne Lösung: leere Felder schwarz, Vorgaben farbig', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BoardView(given: _given, solution: _given, colors: _colors),
        ),
      ),
    );
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final v = _given[r][c];
        if (v == null) {
          expect(colorOf(tester, r, c), Colors.black, reason: '($r,$c)');
          expect(find.byKey(Key('given-$r-$c')), findsNothing);
        } else {
          final (red, green, blue) = _colors[v];
          expect(colorOf(tester, r, c), Color.fromARGB(255, red, green, blue));
          expect(find.byKey(Key('given-$r-$c')), findsOneWidget);
        }
      }
    }
  });

  testWidgets('Joker-Felder im Grün-Blau-Ton, Rest normal', (tester) async {
    const jokers = {(0, 0), (2, 3)};
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BoardView(
            given: _given,
            solution: _solution,
            colors: _colors,
            jokers: jokers,
          ),
        ),
      ),
    );
    final (jr, jg, jb) = jokerColor(_colors);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final (red, green, blue) = jokers.contains((r, c))
            ? (jr, jg, jb)
            : _colors[_solution[r][c]];
        expect(
          colorOf(tester, r, c),
          Color.fromARGB(255, red, green, blue),
          reason: '($r,$c)',
        );
      }
    }
    // Joker sind fotografierte Felder und behalten ihre Markierung.
    expect(find.byKey(const Key('given-0-0')), findsOneWidget);
  });

  testWidgets('abgedunkelte Vorgaben: 70 % Schwarz, keine Punkte', (
    tester,
  ) async {
    const jokers = {(0, 0)};
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BoardView(
            given: _given,
            solution: _solution,
            colors: _colors,
            jokers: jokers,
            darkenGiven: true,
          ),
        ),
      ),
    );
    Color dark((int, int, int) rgb) => Color.fromARGB(
      255,
      (rgb.$1 * 0.3).round(),
      (rgb.$2 * 0.3).round(),
      (rgb.$3 * 0.3).round(),
    );
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        expect(find.byKey(Key('given-$r-$c')), findsNothing);
        final base = jokers.contains((r, c))
            ? jokerColor(_colors)
            : _colors[_solution[r][c]];
        final (red, green, blue) = base;
        expect(
          colorOf(tester, r, c),
          _given[r][c] == null
              ? Color.fromARGB(255, red, green, blue)
              : dark(base),
          reason: '($r,$c)',
        );
      }
    }
  });
}
