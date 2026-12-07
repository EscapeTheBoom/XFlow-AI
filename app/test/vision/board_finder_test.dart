import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/vision/board_finder.dart';

import 'synthetic_board.dart';

void main() {
  group('otsuThreshold', () {
    test('trennt zwei Gipfel', () {
      final hist = List<int>.filled(256, 0)
        ..[20] = 100
        ..[200] = 100;
      final t = otsuThreshold(hist);
      expect(t, inInclusiveRange(20, 199));
    });

    test('ungleich große Gipfel: Schwelle liegt zwischen ihnen', () {
      final hist = List<int>.filled(256, 0);
      for (var v = 20; v < 40; v++) {
        hist[v] = 50;
      }
      for (var v = 170; v < 200; v++) {
        hist[v] = 5;
      }
      expect(otsuThreshold(hist), inInclusiveRange(39, 169));
    });
  });

  group('findBoard', () {
    test('frontales Foto', () {
      final photo = renderPhoto();
      expectCorners(findBoard(photo.image), photo.wellCorners);
    });

    test('schräg aufgenommen, mit Rauschen und Helligkeitsverlauf', () {
      final photo = renderPhoto(
        frame: const [
          (x: 110, y: 170),
          (x: 500, y: 140),
          (x: 540, y: 650),
          (x: 70, y: 610),
        ],
        noise: 12,
        lightFrom: 1.1,
        lightTo: 0.8,
      );
      expectCorners(findBoard(photo.image), photo.wellCorners);
    });

    test('gelber Rahmen, schräg', () {
      final photo = renderPhoto(
        frame: const [
          (x: 110, y: 170),
          (x: 500, y: 140),
          (x: 540, y: 650),
          (x: 70, y: 610),
        ],
        frameColor: yellowFrame,
        noise: 8,
      );
      expectCorners(findBoard(photo.image), photo.wellCorners);
    });

    test('ohne Brett -> null', () {
      expect(findBoard(renderPhoto(withBoard: false).image), isNull);
    });
  });
}
