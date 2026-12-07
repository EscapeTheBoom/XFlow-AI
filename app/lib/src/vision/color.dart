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

/// 8-Bit-RGB-Farbe (Rot, Grün, Blau).
typedef RgbColor = (int, int, int);

/// Wandelt [Hsv] (OpenCV-Maßstab) zurück in 8-Bit-RGB.
RgbColor hsvToRgb(Hsv hsv) {
  final v = hsv.v.toDouble();
  final c = v * hsv.s / 255;
  final hp = (hsv.h * 2 % 360) / 60;
  final x = c * (1 - ((hp % 2) - 1).abs());
  final (r1, g1, b1) = switch (hp.floor()) {
    0 => (c, x, 0.0),
    1 => (x, c, 0.0),
    2 => (0.0, c, x),
    3 => (0.0, x, c),
    4 => (x, 0.0, c),
    _ => (c, 0.0, x),
  };
  final m = v - c;
  int ch(double u) => (u + m).round().clamp(0, 255);
  return (ch(r1), ch(g1), ch(b1));
}
