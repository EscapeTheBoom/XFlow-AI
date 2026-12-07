import 'dart:math';

import 'color.dart';

/// Ab dieser Sättigung/Helligkeit zählt ein Pixel als farbig; darunter ist es
/// Teil der schwarzen Mulde (oder ihres Fünfeck-Reliefs).
const int minSaturation = 90;
const int minValue = 70;

/// Unter diesem Anteil farbiger Pixel ist eine Zelle leer.
const double minColoredFraction = 0.3;

/// Ab diesem Anteil farbiger Pixel ist die Belegung voll glaubwürdig.
const double fullColoredFraction = 0.6;

/// Pixel innerhalb dieser Hue-Distanz zum Prototyp „stimmen zu“.
const int hueAgreement = 8;

/// Unterhalb dieser Konfidenz gilt eine Zelle als unsicher.
const double minConfidence = 0.5;

/// Auswertung einer Zelle.
final class CellReading {
  const CellReading({
    required this.color,
    required this.confidence,
    required this.coloredFraction,
    this.hue,
    this.saturation,
    this.value,
    this.outlier = false,
  });

  /// Erkannte Farbe, `null` = leer.
  final StoneColor? color;

  /// 0 (geraten) … 1 (eindeutig).
  final double confidence;

  /// Anteil farbiger Pixel in der Zelle.
  final double coloredFraction;

  /// Median von Farbton/Sättigung/Helligkeit der farbigen Pixel (nur bei Farbe).
  final double? hue;
  final int? saturation;
  final int? value;

  /// Weicht in Sättigung/Helligkeit deutlich von Steinen gleicher Farbe ab.
  final bool outlier;

  bool get isEmpty => color == null;

  /// Soll der Nutzer diese Zelle bestätigen?
  bool get uncertain => outlier || confidence < minConfidence;

  CellReading markOutlier() => CellReading(
    color: color,
    confidence: confidence,
    coloredFraction: coloredFraction,
    hue: hue,
    saturation: saturation,
    value: value,
    outlier: true,
  );

  @override
  String toString() =>
      'CellReading(${color?.name ?? 'leer'}, '
      'konf ${confidence.toStringAsFixed(2)}'
      '${outlier ? ', abweichend' : ''})';
}

/// Klassifiziert die Pixel einer Zelle (am besten nur ihr Inneres).
CellReading classifyCell(List<Hsv> pixels) {
  if (pixels.isEmpty) {
    return const CellReading(color: null, confidence: 0, coloredFraction: 0);
  }
  final colored = [
    for (final p in pixels)
      if (p.s >= minSaturation && p.v >= minValue) p,
  ];
  final fraction = colored.length / pixels.length;
  if (fraction < minColoredFraction) {
    return CellReading(
      color: null,
      confidence: 1 - fraction,
      coloredFraction: fraction,
    );
  }
  // Rot liegt um 0/180: obere Farbtöne nach unten falten (178 -> -2).
  final hues = [for (final p in colored) p.h > 160 ? p.h - 180 : p.h];
  final hue = _median(hues);
  final ranked = [...StoneColor.values]
    ..sort((a, b) => (hue - a.hue).abs().compareTo((hue - b.hue).abs()));
  final best = ranked[0];
  final d1 = (hue - best.hue).abs(), d2 = (hue - ranked[1].hue).abs();
  // 0 = genau zwischen zwei Farben, 1 = genau auf dem Prototyp.
  final margin = (d2 - d1) / (d2 + d1 + 1e-6);
  final agree =
      hues.where((h) => (h - best.hue).abs() < hueAgreement).length /
      hues.length;
  return CellReading(
    color: best,
    confidence: min(margin, agree) * min(1.0, fraction / fullColoredFraction),
    coloredFraction: fraction,
    hue: hue,
    saturation: _median([for (final p in colored) p.s]).round(),
    value: _median([for (final p in colored) p.v]).round(),
  );
}

double _median(List<int> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid].toDouble()
      : (sorted[mid - 1] + sorted[mid]) / 2;
}
