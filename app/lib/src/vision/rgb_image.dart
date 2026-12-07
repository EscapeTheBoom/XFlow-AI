import 'dart:typed_data';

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
  throw UnimplementedError('downscale');
}

/// Dekodiert JPEG/PNG/… und wendet die EXIF-Drehung an (Handyfotos sind oft
/// nur per EXIF hochkant). Liefert `null`, wenn die Daten kein Bild sind.
RgbImage? decodeRgbImage(Uint8List bytes) {
  throw UnimplementedError('decodeRgbImage');
}
