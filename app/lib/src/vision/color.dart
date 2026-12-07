/// Farbmodell der Erkennung: HSV im OpenCV-Maßstab und die vier Steinfarben.
library;

import 'dart:math';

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
  final v = max(r, max(g, b));
  final diff = v - min(r, min(g, b));
  if (diff == 0) return (h: 0, s: 0, v: v);
  final s = (diff * 255 / v).round();
  final double deg;
  if (v == r) {
    deg = 60 * (g - b) / diff;
  } else if (v == g) {
    deg = 120 + 60 * (b - r) / diff;
  } else {
    deg = 240 + 60 * (r - g) / diff;
  }
  final h = ((deg < 0 ? deg + 360 : deg) / 2).round();
  return (h: h >= 180 ? h - 180 : h, s: s, v: v);
}
