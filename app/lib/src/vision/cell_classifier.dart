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

/// Standard-Farbtöne der Steine (Prototypen aus dem Referenzfoto).
final Map<StoneColor, double> defaultHues = Map.unmodifiable({
  for (final c in StoneColor.values) c: c.hue.toDouble(),
});

/// Klassifiziert die Pixel einer Zelle (am besten nur ihr Inneres) gegen die
/// Farbtöne [hues] (Standard: [defaultHues]).
CellReading classifyCell(List<Hsv> pixels, {Map<StoneColor, double>? hues}) {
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
  final ranked = [
    ...StoneColor.values,
  ]..sort((a, b) => (hue - proto[a]!).abs().compareTo((hue - proto[b]!).abs()));
  final best = ranked[0];
  final d1 = (hue - proto[best]!).abs(), d2 = (hue - proto[ranked[1]]!).abs();
  // 0 = genau zwischen zwei Farben, 1 = genau auf dem Prototyp.
  final margin = (d2 - d1) / (d2 + d1 + 1e-6);
  final agree =
      pixelHues.where((h) => (h - proto[best]!).abs() < hueAgreement).length /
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

/// So weit darf ein kalibrierter Farbton vom Standard abweichen.
const double maxHueShift = 15;

/// Passt die Farbtöne an die Aufnahme an (Weißabgleich, Überbelichtung).
///
/// Die Farbtöne der Steine werden in Gruppen geteilt (Lücke mindestens
/// [minClusterGap]); die Gruppen werden in Farbtonreihenfolge Rot < Orange <
/// Grün < Cyan den Farben zugeordnet, so dass die Summe der Abstände zum
/// Standard minimal ist und keine Gruppe weiter als [maxHueShift] wandert.
/// Fehlende Farben behalten ihren Standard; passt keine Zuordnung, bleibt es
/// bei [defaultHues]. Beispiel Webcam: Orange erscheint bei 30, Grün bei 41.
Map<StoneColor, double> calibrateHues(Iterable<CellReading> cells) {
  final hues = [
    for (final c in cells)
      if (c.hue != null) c.hue!,
  ]..sort();
  if (hues.isEmpty) return defaultHues;
  final clusters = <List<double>>[
    [hues.first],
  ];
  for (final h in hues.skip(1)) {
    if (h - clusters.last.last >= minClusterGap) {
      clusters.add([h]);
    } else {
      clusters.last.add(h);
    }
  }
  if (clusters.length > StoneColor.values.length) return defaultHues;
  final centers = [for (final c in clusters) _medianD(c)];

  // Reihenfolgetreue Zuordnung Gruppe -> Farbe mit minimalen Kosten.
  List<int>? bestPick;
  var bestCost = double.infinity;
  void search(List<int> pick) {
    if (pick.length == centers.length) {
      var cost = 0.0;
      for (var i = 0; i < pick.length; i++) {
        final d = (centers[i] - StoneColor.values[pick[i]].hue).abs();
        if (d > maxHueShift) return;
        cost += d;
      }
      if (cost < bestCost) {
        bestCost = cost;
        bestPick = [...pick];
      }
      return;
    }
    final from = pick.isEmpty ? 0 : pick.last + 1;
    for (var k = from; k < StoneColor.values.length; k++) {
      search([...pick, k]);
    }
  }

  search([]);
  if (bestPick == null) return defaultHues;
  return Map.unmodifiable({
    ...defaultHues,
    for (var i = 0; i < centers.length; i++)
      StoneColor.values[bestPick![i]]: centers[i],
  });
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
