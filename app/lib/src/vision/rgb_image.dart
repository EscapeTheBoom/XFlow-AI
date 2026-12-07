import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Schlankes RGB-Bild (8 Bit je Kanal, zeilenweise, ohne Alpha).
///
/// Die Erkennung arbeitet nur auf diesem Typ, damit sie ohne Flutter und
/// unabhängig vom Dekoder läuft. Das Dekodieren übernimmt [decodeRgbImage].
final class RgbImage {
  RgbImage(this.width, this.height, this.data)
    : assert(width > 0 && height > 0),
      assert(data.length == width * height * 3);

  /// Leeres (schwarzes) Bild.
  RgbImage.blank(int width, int height)
    : this(width, height, Uint8List(width * height * 3));

  final int width;
  final int height;

  /// R, G, B je Pixel, Zeile für Zeile.
  final Uint8List data;

  int offset(int x, int y) => (y * width + x) * 3;

  (int, int, int) pixel(int x, int y) {
    final o = offset(x, y);
    return (data[o], data[o + 1], data[o + 2]);
  }

  void setPixel(int x, int y, int r, int g, int b) {
    final o = offset(x, y);
    data[o] = r;
    data[o + 1] = g;
    data[o + 2] = b;
  }
}

/// Verkleinert [image] per Flächenmittelung, sodass die längere Kante
/// höchstens [maxEdge] Pixel hat. Kleinere Bilder kommen unverändert zurück.
RgbImage downscale(RgbImage image, int maxEdge) {
  final longest = max(image.width, image.height);
  if (longest <= maxEdge) return image;
  final w = max(1, (image.width * maxEdge / longest).round());
  final h = max(1, (image.height * maxEdge / longest).round());
  final out = RgbImage.blank(w, h);
  final sx = image.width / w, sy = image.height / h;
  for (var y = 0; y < h; y++) {
    final y0 = (y * sy).floor();
    final y1 = max(y0 + 1, ((y + 1) * sy).floor());
    for (var x = 0; x < w; x++) {
      final x0 = (x * sx).floor();
      final x1 = max(x0 + 1, ((x + 1) * sx).floor());
      var r = 0, g = 0, b = 0;
      for (var yy = y0; yy < y1; yy++) {
        var o = image.offset(x0, yy);
        for (var xx = x0; xx < x1; xx++, o += 3) {
          r += image.data[o];
          g += image.data[o + 1];
          b += image.data[o + 2];
        }
      }
      final n = (x1 - x0) * (y1 - y0);
      out.setPixel(x, y, r ~/ n, g ~/ n, b ~/ n);
    }
  }
  return out;
}

/// Dekodiert JPEG/PNG/… und wendet die EXIF-Drehung an (Handyfotos sind oft
/// nur per EXIF hochkant). Liefert `null`, wenn die Daten kein Bild sind.
RgbImage? decodeRgbImage(Uint8List bytes) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Object {
    return null;
  }
  if (decoded == null) return null;
  final upright = img
      .bakeOrientation(decoded)
      .convert(format: img.Format.uint8, numChannels: 3);
  return RgbImage(
    upright.width,
    upright.height,
    Uint8List.fromList(upright.getBytes(order: img.ChannelOrder.rgb)),
  );
}
