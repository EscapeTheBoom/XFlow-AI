import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:xflow_ai/src/vision/rgb_image.dart';

RgbImage _filled(int w, int h, (int, int, int) Function(int x, int y) f) {
  final out = RgbImage.blank(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final (r, g, b) = f(x, y);
      out.setPixel(x, y, r, g, b);
    }
  }
  return out;
}

img.Image _toImage(RgbImage src) => img.Image.fromBytes(
  width: src.width,
  height: src.height,
  bytes: src.data.buffer,
  numChannels: 3,
);

void main() {
  group('downscale', () {
    test('kleine Bilder bleiben unverändert', () {
      final small = RgbImage.blank(40, 30);
      expect(identical(downscale(small, 100), small), isTrue);
    });

    test(
      'längere Kante wird auf maxEdge begrenzt, Seitenverhältnis bleibt',
      () {
        final out = downscale(RgbImage.blank(400, 300), 100);
        expect((out.width, out.height), (100, 75));
      },
    );

    test('mittelt die Fläche statt einzelne Pixel zu picken', () {
      // 4x2, links Schwarz/Weiß im Schachbrett, rechts Rot.
      final src = _filled(
        4,
        2,
        (x, y) => x < 2
            ? ((x + y).isEven ? (0, 0, 0) : (255, 255, 255))
            : (200, 0, 0),
      );
      final out = downscale(src, 2);
      expect((out.width, out.height), (2, 1));
      final (r, g, b) = out.pixel(0, 0);
      expect([r, g, b], everyElement(inInclusiveRange(126, 129)));
      expect(out.pixel(1, 0), (200, 0, 0));
    });
  });

  group('decodeRgbImage', () {
    test('PNG wird verlustfrei gelesen', () {
      final src = _filled(5, 3, (x, y) => (x * 50, y * 100, 7));
      final out = decodeRgbImage(img.encodePng(_toImage(src)))!;
      expect((out.width, out.height), (5, 3));
      expect(out.data, src.data);
    });

    test('kein Bild -> null', () {
      expect(decodeRgbImage(Uint8List.fromList([1, 2, 3, 4, 5])), isNull);
    });

    test('EXIF-Drehung wird angewandt (Hochkantfoto)', () {
      // 32x16: links Rot, rechts Blau. Orientation 6 = um 90° im Uhrzeigersinn
      // drehen -> 16x32, oben Rot, unten Blau.
      final src = _toImage(
        _filled(32, 16, (x, y) => x < 16 ? (220, 0, 0) : (0, 0, 220)),
      );
      src.exif.imageIfd.orientation = 6;
      final out = decodeRgbImage(img.encodeJpg(src, quality: 95))!;
      expect((out.width, out.height), (16, 32));
      final (tr, _, tb) = out.pixel(8, 4);
      final (br, _, bb) = out.pixel(8, 28);
      expect(tr, greaterThan(tb), reason: 'oben rot');
      expect(bb, greaterThan(br), reason: 'unten blau');
    });
  });
}
