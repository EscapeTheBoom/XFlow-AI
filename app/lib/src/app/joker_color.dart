/// Grün-Blau-Ton für Joker-Felder (GROK): bewusst kaum von Grün und Cyan
/// zu unterscheiden.
library;

import '../vision/color.dart';

/// Fester Ton, wenn Grün oder Cyan auf dem Brett fehlt (OpenCV-Hue ≈ 70).
const RgbColor fallbackJokerColor = (95, 210, 135);

/// Mittel aus der grünen und der cyanfarbenen Steinfarbe der Palette, damit
/// der Ton zur Beleuchtung des Fotos passt; sonst [fallbackJokerColor].
RgbColor jokerColor(List<RgbColor?> palette) {
  final green = _closest(palette, 45, 33, 70);
  final cyan = _closest(palette, 93, 75, 115);
  if (green == null || cyan == null) return fallbackJokerColor;
  int mid(int a, int b) => ((a + b) / 2).round();
  return (
    mid(green.$1, cyan.$1),
    mid(green.$2, cyan.$2),
    mid(green.$3, cyan.$3),
  );
}

/// Farbe mit OpenCV-Hue in [lo, hi], die [target] am nächsten liegt.
RgbColor? _closest(List<RgbColor?> palette, int target, int lo, int hi) {
  RgbColor? best;
  var bestDist = 1 << 30;
  for (final c in palette) {
    if (c == null) continue;
    final hsv = rgbToHsv(c.$1, c.$2, c.$3);
    if (hsv.s < 60 || hsv.h < lo || hsv.h > hi) continue;
    final d = (hsv.h - target).abs();
    if (d < bestDist) {
      best = c;
      bestDist = d;
    }
  }
  return best;
}
