import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/solver/solver.dart';
import 'package:xflow_ai/src/vision/rgb_image.dart';

import '../vision/synthetic_board.dart';

/// Farbindex -> Steinfarbe des synthetischen Fotos (0 Rot … 3 Cyan).
const _rgbOf = [red, orange, lime, cyan];

/// Eindeutig lösbares Rätsel (die Lösung ist [_uniqueSolution]).
const Grid _uniqueGiven = [
  [0, null, null, 3],
  [null, 3, 0, null],
  [1, null, null, 2],
  [null, 2, 1, null],
];

const SolvedGrid _uniqueSolution = [
  [0, 1, 2, 3],
  [2, 3, 0, 1],
  [1, 0, 3, 2],
  [3, 2, 1, 0],
];

List<List<Rgb?>> _layoutOf(Grid grid) => [
  for (final row in grid) [for (final v in row) v == null ? null : _rgbOf[v]],
];

Uint8List _png(RgbImage image) {
  final out = img.Image(width: image.width, height: image.height);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final (r, g, b) = image.pixel(x, y);
      out.setPixelRgb(x, y, r, g, b);
    }
  }
  return img.encodePng(out);
}

void main() {
  test('Vorbedingung: Testrätsel ist eindeutig', () {
    expect(countSolutions(_uniqueGiven), 1);
    expect(isValidSolution(_uniqueSolution), isTrue);
  });

  test('eindeutiges Rätsel: Vorgaben und Lösung', () {
    final result = analyzePhoto(
      _png(renderPhoto(layout: _layoutOf(_uniqueGiven)).image),
    );
    expect(result, isA<Solved>());
    final solved = result as Solved;
    expect(solved.given, _uniqueGiven);
    expect(solved.solution, _uniqueSolution);
    expect(solved.palette, hasLength(4));
  });

  test('mehrere Lösungen: die erste gefundene', () {
    final result = analyzePhoto(_png(renderPhoto().image));
    expect(result, isA<Solved>());
    final solved = result as Solved;
    expect(solved.given, referenceGrid);
    final expected = solve(referenceGrid);
    expect(expected, isA<Multiple>());
    expect(solved.solution, (expected as Multiple).first);
  });

  test('kein Bild -> PhotoUnreadable', () {
    expect(
      analyzePhoto(Uint8List.fromList([1, 2, 3, 4])),
      isA<PhotoUnreadable>(),
    );
  });

  test('kein Rahmen im Foto -> BoardNotFound', () {
    expect(
      analyzePhoto(_png(renderPhoto(withBoard: false).image)),
      isA<BoardNotFound>(),
    );
  });

  test('widersprüchliche Vorgaben -> NoSolutionFound', () {
    // Zweimal Cyan in der letzten Spalte (nicht benachbart).
    final layout = _layoutOf(_uniqueGiven)..[3][3] = cyan;
    final result = analyzePhoto(_png(renderPhoto(layout: layout).image));
    expect(result, isA<NoSolutionFound>());
    final none = result as NoSolutionFound;
    final given = [
      for (final row in _uniqueGiven) [...row],
    ]..[3][3] = 3;
    expect(none.given, given);
    expect(none.palette, hasLength(4));
    // Für GROK: erzwungene Lösung mit einem Joker liegt schon bereit.
    expect(none.forced, isNotNull);
    expect(none.forced!.jokers, hasLength(1));
    expect(isValidSolution(none.forced!.solution), isTrue);
  });

  test('widerspruchsfrei, aber unlösbar -> NoSolutionFound', () {
    // Zeile 0 lässt für (0,1) nur Orange, Spalte 1 enthält Orange schon.
    const given = [
      [0, null, 2, 3],
      [null, null, null, null],
      [null, 1, null, null],
      [null, null, null, null],
    ];
    expect(solve(given), isA<NoSolution>());
    final result = analyzePhoto(
      _png(renderPhoto(layout: _layoutOf(given)).image),
    );
    expect(result, isA<NoSolutionFound>());
    final none = result as NoSolutionFound;
    expect(none.given, given);
    expect(none.forced, isNotNull);
    expect(none.forced!.jokers, hasLength(1));
  });
}
