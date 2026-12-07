import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/board_view.dart';
import 'package:xflow_ai/src/vision/color.dart';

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

Future<void> _pump(WidgetTester tester) => tester.pumpWidget(
  const MaterialApp(
    home: Scaffold(
      body: BoardView(given: _given, solution: _solution),
    ),
  ),
);

void main() {
  test('vier unterscheidbare Anzeigefarben', () {
    final colors = StoneColor.values.map(displayColor).toSet();
    expect(colors, hasLength(StoneColor.values.length));
  });

  testWidgets('jede Zelle in der Farbe der Lösung', (tester) async {
    await _pump(tester);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final cell = tester.widget<Container>(find.byKey(Key('cell-$r-$c')));
        final deco = cell.decoration! as BoxDecoration;
        expect(
          deco.color,
          displayColor(StoneColor.values[_solution[r][c]]),
          reason: 'Zelle ($r,$c)',
        );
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
}
