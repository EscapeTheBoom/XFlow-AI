/// Echte Webcam-Aufnahmen aus dem Android-Emulator: Brett in der Hand,
/// leicht schräg, Spiegelungen, blasse Farben. Einmal gelber, einmal weißer
/// Rahmen. Die Fotos sind auf das Brett und seine Umgebung zugeschnitten.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/solver/solver.dart';
import 'package:xflow_ai/src/vision/board_reader.dart';
import 'package:xflow_ai/src/vision/rgb_image.dart';

// Farbindizes wie im Solver-Grid.
const int? _ = null;
const r = 0, o = 1, l = 2, c = 3;

const Map<String, Grid> _photos = {
  // Nur drei Farben: Palette Rot 0, Grün 1, Cyan 2.
  'webcam_gelber_rahmen.png': [
    [2, 1, _, _],
    [0, _, _, 2],
    [_, _, _, 1],
    [1, _, _, _],
  ],
  'webcam_weisser_rahmen.png': [
    [c, _, _, o],
    [o, _, c, l],
    [l, _, _, r],
    [_, _, l, _],
  ],
};

void main() {
  for (final MapEntry(key: name, value: expected) in _photos.entries) {
    group(name, () {
      final bytes = File('test/fixtures/$name').readAsBytesSync();

      test('Raster wird korrekt erkannt', () {
        final reading = readBoard(decodeRgbImage(bytes)!);
        expect(reading, isNotNull, reason: 'Spielfeld nicht gefunden');
        expect(
          reading!.toGrid(),
          expected,
          reason: reading.cells.map((row) => row.join('  ')).join('\n'),
        );
      });

      test(
        'auch mit schwarzen Balken ober- und unterhalb (Bildschirmfoto)',
        () {
          // Große schwarze Flächen verschieben die globale Helligkeitsschwelle.
          final photo = img.decodePng(bytes)!;
          final padded = img.Image(width: photo.width, height: photo.height * 2)
            ..clear(img.ColorRgb8(0, 0, 0));
          img.compositeImage(padded, photo, dstY: photo.height ~/ 4);
          final reading = readBoard(decodeRgbImage(img.encodePng(padded))!);
          expect(reading?.toGrid(), expected);
        },
      );

      test('App liefert eine gültige Lösung', () {
        final result = analyzePhoto(bytes);
        expect(result, isA<Solved>());
        final solved = result as Solved;
        expect(solved.given, expected);
        expect(isValidSolution(solved.solution), isTrue);
        for (var y = 0; y < size; y++) {
          for (var x = 0; x < size; x++) {
            if (expected[y][x] != null) {
              expect(solved.solution[y][x], expected[y][x]);
            }
          }
        }
      });
    });
  }
}
