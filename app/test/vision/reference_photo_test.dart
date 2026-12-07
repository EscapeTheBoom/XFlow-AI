/// Gegenprobe mit einem echten Foto, das nicht im Repo liegt (privater
/// Hintergrund). Läuft nur, wenn XFLOW_PHOTO auf die Datei zeigt:
///
///     $env:XFLOW_PHOTO = 'C:\pfad\XFlow_Sudoku.jpeg'; flutter test test/vision
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/vision/board_reader.dart';
import 'package:xflow_ai/src/vision/rgb_image.dart';

import 'synthetic_board.dart' show referenceGrid;

void main() {
  final path = Platform.environment['XFLOW_PHOTO'];

  test(
    'Referenzfoto: R..L / L... / .LR. / ORLC, oben links zur Bestätigung',
    () {
      final image = decodeRgbImage(File(path!).readAsBytesSync())!;
      final reading = readBoard(image);
      expect(reading, isNotNull, reason: 'Rahmen nicht gefunden');
      // ignore: avoid_print
      print(reading!.cells.map((row) => row.join('  ')).join('\n'));
      expect(reading.toGrid(), referenceGrid);
      expect(reading.uncertainCells, [(0, 0)]);
    },
    skip: path == null ? 'XFLOW_PHOTO nicht gesetzt' : false,
  );
}
