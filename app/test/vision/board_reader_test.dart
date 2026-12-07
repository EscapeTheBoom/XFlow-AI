import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:xflow_ai/src/solver/solver.dart';
import 'package:xflow_ai/src/vision/board_reader.dart';
import 'package:xflow_ai/src/vision/color.dart';
import 'package:xflow_ai/src/vision/rgb_image.dart';

import 'synthetic_board.dart';

const _skewed = [
  (x: 110.0, y: 170.0),
  (x: 500.0, y: 140.0),
  (x: 540.0, y: 650.0),
  (x: 70.0, y: 610.0),
];

/// Referenzlayout, aber oben links ein normal heller roter Stein.
List<List<Rgb?>> _brightRed() => [
  for (final row in referenceLayout) [...row],
]..[0][0] = red;

void main() {
  test('frontales Foto: Raster des Referenzfotos', () {
    final reading = readBoard(renderPhoto().image);
    expect(reading, isNotNull);
    expect(reading!.toGrid(), referenceGrid);
  });

  test('Dunkelrot zählt als Rot, wird aber zur Bestätigung markiert', () {
    // Wie im Prototyp: oben links ist der einzige dunkle unter drei roten
    // Steinen und fällt deshalb als abweichend auf.
    final reading = readBoard(renderPhoto().image)!;
    expect(reading.cells[0][0].color, StoneColor.red);
    expect(reading.cells[0][0].outlier, isTrue);
    expect(reading.uncertainCells, [(0, 0)]);
  });

  test('einheitliche Steine: nichts unsicher', () {
    final reading = readBoard(renderPhoto(layout: _brightRed()).image)!;
    expect(reading.toGrid(), referenceGrid);
    expect(reading.uncertainCells, isEmpty);
  });

  test('schräg, verrauscht, ungleich beleuchtet', () {
    final photo = renderPhoto(
      frame: _skewed,
      layout: _brightRed(),
      noise: 12,
      lightFrom: 1.1,
      lightTo: 0.8,
    );
    final reading = readBoard(photo.image)!;
    expect(reading.toGrid(), referenceGrid);
    expect(reading.uncertainCells, isEmpty);
  });

  test('übersteht JPEG-Kompression (über decodeRgbImage)', () {
    final photo = renderPhoto(frame: _skewed, noise: 6);
    final jpeg = img.encodeJpg(
      img.Image.fromBytes(
        width: photo.image.width,
        height: photo.image.height,
        bytes: photo.image.data.buffer,
        numChannels: 3,
      ),
      quality: 80,
    );
    final reading = readBoard(decodeRgbImage(jpeg)!)!;
    expect(reading.toGrid(), referenceGrid);
  });

  test('große Fotos: Ecken in Koordinaten des Originalbilds', () {
    final photo = renderPhoto(width: 1500, height: 2000);
    final reading = readBoard(photo.image)!;
    expect(reading.toGrid(), referenceGrid);
    expectCorners(reading.corners, photo.wellCorners);
  });

  test('abweichender Stein gleicher Farbe wird als unsicher markiert', () {
    // Drei normale grüne Steine und ein blasser bei (0,3).
    final layout = _brightRed()..[0][3] = paleLime;
    final reading = readBoard(renderPhoto(layout: layout).image)!;
    expect(reading.cells[0][3].color, StoneColor.lime);
    expect(reading.uncertainCells, [(0, 3)]);
  });

  test('ohne Brett -> null', () {
    expect(readBoard(renderPhoto(withBoard: false).image), isNull);
  });

  test('Ergebnis geht direkt in den Solver', () {
    final grid = readBoard(renderPhoto().image)!.toGrid();
    // Das Referenzrätsel hat nach den bisherigen Regeln mehrere Lösungen;
    // hier zählt nur, dass das Raster gültige Vorgaben ergibt.
    expect(solve(grid), anyOf(isA<Unique>(), isA<Multiple>()));
  });
}
