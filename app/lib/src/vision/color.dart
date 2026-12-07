/// Farbmodell der Erkennung: HSV im OpenCV-Maßstab und die vier Steinfarben.
library;

/// HSV wie in OpenCV: Farbton 0..179 (Grad / 2), Sättigung und Helligkeit
/// 0..255. So bleiben die Schwellen aus dem Python-Prototyp direkt gültig.
typedef Hsv = ({int h, int s, int v});

/// Die vier Steinfarben. [index] ist der Farbwert im Solver-Grid (0..3).
enum StoneColor {
  red(2),
  orange(17),
  lime(36),
  cyan(93);

  const StoneColor(this.hue);

  /// Prototyp-Farbton (OpenCV-Hue), aus dem Referenzfoto abgeleitet.
  /// Dunkelrote Steine zählen als [red].
  final int hue;
}

/// Wandelt 8-Bit-RGB in [Hsv] um (gleiche Formel wie `cv2.COLOR_RGB2HSV`).
Hsv rgbToHsv(int r, int g, int b) {
  throw UnimplementedError('rgbToHsv');
}
