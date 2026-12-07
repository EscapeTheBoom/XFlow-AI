import 'dart:math';

import 'color.dart';

/// Ab dieser Buntheit (Chroma = max - min der RGB-Kanäle, = s * v / 255) und
/// Helligkeit zählt ein Pixel als farbig; darunter ist es Teil der schwarzen
/// Mulde (oder ihres Fünfeck-Reliefs). Chroma statt Sättigung, weil
/// überbelichtete Webcam-Steine blass (s ~70), aber hell sind, während
/// dunkle Mulden mit Farbstich hohe Sättigung bei wenig Chroma haben.
const int minChroma = 45;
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

  /// Erkannte Farbe als Index in die Farbtöne (Palette) der Klassifizierung,
  /// `null` = leer.
  final int? color;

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
      'CellReading(${color == null ? 'leer' : 'Farbe $color'}, '
      'konf ${confidence.toStringAsFixed(2)}'
      '${outlier ? ', abweichend' : ''})';
}

/// Standard-Farbtöne der Steine (Prototypen aus dem Referenzfoto), in der
/// Reihenfolge von [StoneColor].
final List<double> defaultHues = List.unmodifiable([
  for (final c in StoneColor.values) c.hue.toDouble(),
]);

/// Klassifiziert die Pixel einer Zelle (am besten nur ihr Inneres) gegen die
/// Farbtöne [hues] (Standard: [defaultHues]); Ergebnis ist der Index des
/// nächsten Farbtons.
CellReading classifyCell(List<Hsv> pixels, {List<double>? hues}) {
  final proto = hues ?? defaultHues;
  if (pixels.isEmpty) {
    return const CellReading(color: null, confidence: 0, coloredFraction: 0);
  }
  final colored = [
    for (final p in pixels)
      if (p.s * p.v >= minChroma * 255 && p.v >= minValue) p,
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
  final pixelHues = [for (final p in colored) p.h > 160 ? p.h - 180 : p.h];
  final hue = _median(pixelHues);
  final ranked = [for (var i = 0; i < proto.length; i++) i]
    ..sort(
      (a, b) =>
          hueDistance(hue, proto[a]).compareTo(hueDistance(hue, proto[b])),
    );
  final best = ranked[0];
  final d1 = hueDistance(hue, proto[best]);
  // 0 = genau zwischen zwei Farben, 1 = genau auf dem Prototyp. Bei nur einer
  // Farbe zählt der Abstand zu einer gedachten Nachbarfarbe.
  final d2 = ranked.length > 1
      ? hueDistance(hue, proto[ranked[1]])
      : minClusterGap * 2;
  final margin = max(0.0, (d2 - d1) / (d2 + d1 + 1e-6));
  final agree =
      pixelHues
          .where((h) => hueDistance(h, proto[best]) < hueAgreement)
          .length /
      pixelHues.length;
  return CellReading(
    color: best,
    confidence: min(margin, agree) * min(1.0, fraction / fullColoredFraction),
    coloredFraction: fraction,
    hue: hue,
    saturation: _median([for (final p in colored) p.s]).round(),
    value: _median([for (final p in colored) p.v]).round(),
  );
}

/// Mindestabstand im Farbton zwischen zwei Gruppen von Steinen.
const double minClusterGap = 7;

/// Höchstzahl der Steinfarben.
const int maxColors = 4;

/// Abstand zweier Farbtöne auf dem Farbkreis (0..90).
double hueDistance(num a, num b) {
  final d = (a - b).abs() % 180;
  return min(d, 180 - d).toDouble();
}

/// Faltet Farbtöne nahe 180 nach unten, damit Rot/Pink nicht zerfällt.
double foldHue(num h) => h > 160 ? h - 180.0 : h.toDouble();

/// Teilt die Farbtöne der Steine eines Fotos in höchstens [maxColors]
/// Gruppen und liefert deren Mittelpunkte (Median) aufsteigend (gefaltet,
/// siehe [foldHue]).
///
/// Gruppen trennt eine Lücke von mindestens [minClusterGap] auf dem
/// Farbkreis; gibt es mehr als [maxColors] Gruppen, zählen nur die größten
/// Lücken. Die Steinfarben selbst sind beliebig, nur ihre Anzahl ist begrenzt.
List<double> groupHues(Iterable<num> hues) {
  final sorted = [for (final h in hues) foldHue(h)]..sort();
  if (sorted.isEmpty) return const [];
  final n = sorted.length;
  // Lücke i liegt hinter sorted[i] (die letzte schließt den Kreis).
  double gap(int i) =>
      i < n - 1 ? sorted[i + 1] - sorted[i] : sorted[0] + 180 - sorted[n - 1];
  final byWidth = [for (var i = 0; i < n; i++) i]
    ..sort((a, b) => gap(b).compareTo(gap(a)));
  final wide = byWidth.where((i) => gap(i) >= minClusterGap).length;
  final cuts = byWidth.take(wide.clamp(1, maxColors)).toList()..sort();

  // Gruppen zwischen aufeinanderfolgenden Schnitten (über den Kreis).
  final groups = <List<double>>[];
  for (var k = 0; k < cuts.length; k++) {
    final from = cuts[k] + 1;
    final to = k + 1 < cuts.length ? cuts[k + 1] : cuts[0] + n;
    groups.add([for (var i = from; i <= to; i++) sorted[i % n]]);
  }
  final centers = [for (final g in groups) _circularMedian(g)]..sort();
  return centers;
}

/// Median einer Gruppe, die über die Faltgrenze reichen kann.
double _circularMedian(List<double> group) {
  // Liegt die Gruppe über der Grenze (-20 … 160), Werte vorn um 180 schieben.
  final spread = group.reduce(max) - group.reduce(min);
  final values = spread > 90
      ? [for (final h in group) h < 0 ? h + 180 : h]
      : [...group];
  values.sort();
  return foldHue(_medianD(values));
}

double _medianD(List<double> sorted) {
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

double _median(List<int> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid].toDouble()
      : (sorted[mid - 1] + sorted[mid]) / 2;
}
