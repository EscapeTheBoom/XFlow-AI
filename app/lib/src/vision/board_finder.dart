import 'homography.dart';
import 'rgb_image.dart';

/// Schwelle nach Otsu für Werte 0..255 (maximiert die Varianz zwischen den
/// Klassen). Pixel `> Schwelle` gehören zur hellen Klasse.
int otsuThreshold(List<int> histogram) {
  throw UnimplementedError('otsuThreshold');
}

/// Sucht die Spielfläche als Loch im silbernen Rahmen und liefert ihre Ecken
/// (oben-links, oben-rechts, unten-rechts, unten-links) in Pixeln von
/// [image], oder `null`, wenn kein passendes Loch da ist.
Quad? findBoard(RgbImage image) {
  throw UnimplementedError('findBoard');
}
